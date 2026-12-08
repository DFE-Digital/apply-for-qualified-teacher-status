# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssessorInterface::DeleteDraftApplicationForm, type: :model do
  subject(:form) { described_class.new(application_form:, confirm:) }

  let(:application_form) { create(:application_form) }
  let(:confirm) { true }

  describe "validations" do
    it { is_expected.to validate_presence_of(:application_form) }
    it { is_expected.to allow_values(true, false).for(:confirm) }

    context "when no selection is made" do
      let(:confirm) { nil }

      it "adds the required selection error" do
        expect(form).to be_invalid
        expect(form.errors[:confirm]).to eq(
          ["Select if you want to delete this draft application"],
        )
      end
    end
  end

  describe "#save" do
    subject(:save) { form.save }

    context "when Yes is selected" do
      it "deletes the confirmed draft using the existing cleanup" do
        teacher = application_form.teacher
        create(:timeline_event, :stage_changed, application_form:)

        expect(save).to be true

        expect(ApplicationForm.exists?(application_form.id)).to be false
        expect(Teacher.exists?(teacher.id)).to be false
        expect(
          TimelineEvent.where(application_form_id: application_form.id),
        ).to be_empty
      end

      it "retains the teacher and their other applications" do
        other_application =
          create(
            :application_form,
            :submitted,
            teacher: application_form.teacher,
          )

        expect(save).to be true

        expect(ApplicationForm.exists?(application_form.id)).to be false
        expect(other_application.reload).to be_persisted
        expect(other_application.teacher).to be_persisted
      end
    end

    context "when No is selected" do
      let(:confirm) { false }

      it "returns true without deleting the draft" do
        expect(save).to be true
        expect(application_form.reload).to be_persisted
      end
    end

    context "when no selection is made" do
      let(:confirm) { nil }

      it "returns false without deleting the draft" do
        expect(save).to be false
        expect(application_form.reload).to be_persisted
      end
    end

    context "when the application has been submitted since it was loaded" do
      let(:application_form) { create(:application_form, :submitted) }

      it "raises InvalidState without deleting the application" do
        expect { save }.to raise_error(described_class::InvalidState)
        expect(application_form.reload).to be_persisted
      end
    end
  end
end
