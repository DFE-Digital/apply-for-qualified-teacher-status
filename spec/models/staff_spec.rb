# frozen_string_literal: true

# == Schema Information
#
# Table name: staff
#
#  id                                               :bigint           not null, primary key
#  archived                                         :boolean          default(FALSE)
#  assess_permission                                :boolean          default(FALSE)
#  azure_ad_uid                                     :string
#  change_email_permission                          :boolean          default(FALSE), not null
#  change_name_permission                           :boolean          default(FALSE), not null
#  change_work_history_and_qualification_permission :boolean          default(FALSE), not null
#  confirmation_sent_at                             :datetime
#  confirmation_token                               :string
#  confirmed_at                                     :datetime
#  current_sign_in_at                               :datetime
#  current_sign_in_ip                               :string
#  email                                            :string           default(""), not null
#  encrypted_password                               :string           default(""), not null
#  failed_attempts                                  :integer          default(0), not null
#  invitation_accepted_at                           :datetime
#  invitation_created_at                            :datetime
#  invitation_limit                                 :integer
#  invitation_sent_at                               :datetime
#  invitation_token                                 :string
#  invitations_count                                :integer          default(0)
#  invited_by_type                                  :string
#  last_sign_in_at                                  :datetime
#  last_sign_in_ip                                  :string
#  locked_at                                        :datetime
#  manage_staff_permission                          :boolean          default(FALSE), not null
#  name                                             :text             default(""), not null
#  remember_created_at                              :datetime
#  reset_password_sent_at                           :datetime
#  reset_password_token                             :string
#  reverse_decision_permission                      :boolean          default(FALSE), not null
#  sign_in_count                                    :integer          default(0), not null
#  support_console_permission                       :boolean          default(FALSE), not null
#  unconfirmed_email                                :string
#  unlock_token                                     :string
#  verify_permission                                :boolean          default(FALSE), not null
#  withdraw_permission                              :boolean          default(FALSE), not null
#  created_at                                       :datetime         not null
#  updated_at                                       :datetime         not null
#  invited_by_id                                    :bigint
#
# Indexes
#
#  index_staff_on_confirmation_token    (confirmation_token) UNIQUE
#  index_staff_on_invitation_token      (invitation_token) UNIQUE
#  index_staff_on_invited_by            (invited_by_type,invited_by_id)
#  index_staff_on_invited_by_id         (invited_by_id)
#  index_staff_on_lower_email           (lower((email)::text)) UNIQUE
#  index_staff_on_reset_password_token  (reset_password_token) UNIQUE
#  index_staff_on_unlock_token          (unlock_token) UNIQUE
#
require "rails_helper"

RSpec.describe Staff, type: :model do
  subject(:staff) { build(:staff) }

  it_behaves_like "an emailable"
  it_behaves_like "an audited record", archived: true

  describe "auditing" do
    subject(:staff) { create(:staff) }

    it "audits changes to every permission column" do
      permission_columns = described_class.column_names.grep(/_permission\z/)

      staff.update!(
        permission_columns.index_with { |column| !staff.public_send(column) },
      )

      expect(staff.audits.last.audited_changes.keys).to match_array(
        permission_columns,
      )
    end

    it "does not audit routine authentication changes" do
      staff

      expect {
        staff.update!(
          current_sign_in_at: Time.current,
          last_sign_in_at: 1.day.ago,
          current_sign_in_ip: "192.0.2.1",
          last_sign_in_ip: "192.0.2.2",
          sign_in_count: 1,
        )
      }.not_to change(staff.audits, :count)
    end

    it "does not audit a credentials-only update" do
      staff

      expect {
        staff.update!(
          password: Faker::Internet.password(min_length: 16),
          reset_password_token: SecureRandom.hex,
          confirmation_token: SecureRandom.hex,
          invitation_token: SecureRandom.hex,
          unlock_token: SecureRandom.hex,
        )
      }.not_to change(staff.audits, :count)
    end
  end

  describe "validations" do
    it { is_expected.to be_valid }

    it { is_expected.to validate_presence_of(:email) }

    it do
      expect(subject).to validate_uniqueness_of(
        :email,
      ).ignoring_case_sensitivity
    end

    it { is_expected.to validate_presence_of(:password) }

    it { is_expected.to validate_presence_of(:name) }
  end

  describe "scopes" do
    describe ".assessors_by_name" do
      subject { described_class.assessors_by_name }

      context "when assess_permission == true" do
        let(:with_assess_permission) { create(:staff, :with_assess_permission) }

        it { is_expected.to include(with_assess_permission) }
      end

      context "when with_assess_permission == false" do
        let(:non_assessor) { create(:staff) }

        it { is_expected.not_to include(non_assessor) }
      end
    end

    describe ".not_archived" do
      subject { described_class.not_archived }

      context "when archived == true" do
        let(:archived) { create(:staff, archived: true) }

        it { is_expected.not_to include(archived) }
      end

      context "when archived == false" do
        let(:archived) { create(:staff, archived: false) }

        it { is_expected.to include(archived) }
      end
    end
  end
end
