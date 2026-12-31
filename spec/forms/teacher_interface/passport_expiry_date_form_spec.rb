# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeacherInterface::PassportExpiryDateForm, type: :model do
  subject(:form) do
    described_class.new(
      application_form:,
      passport_expiry_date:,
      passport_country_of_issue_code:,
    )
  end

  let(:application_form) { build(:application_form) }

  describe "validations" do
    let(:passport_expiry_date) { "" }
    let(:passport_country_of_issue_code) { "GHA" }

    it { is_expected.to validate_presence_of(:application_form) }
    it { is_expected.to validate_presence_of(:passport_expiry_date) }

    it do
      expect(subject).to validate_presence_of(
        :passport_country_of_issue_code,
      ).with_message("Select the country of issue of your passport")
    end

    context "when the expiry date is in the future" do
      let(:passport_expiry_date) do
        { 1 => 2.years.from_now.year, 2 => 1, 3 => 1 }
      end

      it { is_expected.to be_valid }
    end

    context "when the expiry date is in the past" do
      let(:passport_expiry_date) { { 1 => 2000, 2 => 1, 3 => 1 } }

      it { is_expected.to be_valid }
    end

    context "when the expiry date is incomplete" do
      let(:passport_expiry_date) { { 1 => 2030, 2 => nil, 3 => 1 } }

      it "uses the standard missing-date error" do
        expect(form).not_to be_valid
        expect(form.errors[:passport_expiry_date]).to eq(
          ["Enter your passport expiry date"],
        )
      end
    end

    context "with an invalid expiry date" do
      subject(:error_message) { form.errors[:passport_expiry_date] }

      before { form.valid? }

      context "when expiry date has a 2 digit year" do
        let(:passport_expiry_date) { { 1 => 80, 2 => 1, 3 => 1 } }

        it do
          expect(subject).to eq(
            [
              "The passport expiry date must be entered as numbers, " \
                "including the day, month and year. For example, 27 3 2007",
            ],
          )
        end
      end

      context "when expiry date is an invalid date" do
        let(:passport_expiry_date) { { 1 => 1990, 2 => 13, 3 => 40 } }

        it do
          expect(subject).to eq(
            [
              "The passport expiry date must be entered as numbers, " \
                "including the day, month and year. For example, 27 3 2007",
            ],
          )
        end
      end
    end
  end

  describe "#save" do
    let(:passport_country_of_issue_code) { "GHA" }
    let(:passport_expiry_date) do
      { 1 => 2.years.from_now.year, 2 => 1, 3 => 1 }
    end

    it "saves the application form" do
      form.save(validate: true)
      expect(application_form.passport_expiry_date).to eq(
        Date.new(2.years.from_now.year, 1, 1),
      )
    end

    context "with an invalid date" do
      let(:application_form) do
        create(:application_form, passport_expiry_date: Date.new(2030, 1, 1))
      end

      [
        { 1 => 200, 2 => 7, 3 => 23 },
        { 1 => 2025, 2 => 13, 3 => 40 },
        { 1 => 2025, 2 => 2, 3 => 30 },
        { 1 => 2025, 2 => nil, 3 => 23 },
      ].each do |invalid_date|
        context "with #{invalid_date}" do
          let(:passport_expiry_date) { invalid_date.dup }

          it "keeps the saved date and validation errors on Continue" do
            expect(form.save(validate: true)).to be false
            expect(form.errors[:passport_expiry_date]).not_to be_empty
            expect(application_form.reload.passport_expiry_date).to eq(
              Date.new(2030, 1, 1),
            )
            expect(form.passport_expiry_date).to eq(invalid_date)
          end

          it "clears the saved date when saving for later" do
            expect(form.save(validate: false)).to be true
            expect(application_form.reload.passport_expiry_date).to be_nil
          end
        end
      end
    end
  end

  describe "#expiry_date_in_the_past?" do
    let(:passport_country_of_issue_code) { "GHA" }

    context "when passport expiry date is in the past" do
      let(:passport_expiry_date) { { 1 => 2.years.ago.year, 2 => 1, 3 => 1 } }

      it "returns true" do
        expect(form.expiry_date_in_the_past?).to be true
      end
    end

    context "when passport expiry date is today" do
      let(:passport_expiry_date) do
        {
          1 => Date.current.year,
          2 => Date.current.month,
          3 => Date.current.day,
        }
      end

      it "returns false" do
        expect(form.expiry_date_in_the_past?).to be false
      end
    end

    context "when passport expiry date is in the future" do
      let(:passport_expiry_date) do
        { 1 => 2.years.from_now.year, 2 => 1, 3 => 1 }
      end

      it "returns false" do
        expect(form.expiry_date_in_the_past?).to be false
      end
    end

    context "when passport expiry date is nil" do
      let(:passport_expiry_date) { nil }

      it "returns false" do
        expect(form.expiry_date_in_the_past?).to be false
      end
    end

    context "when passport expiry date is already in a date format" do
      let(:passport_expiry_date) { 2.years.ago.to_date }

      it "returns true or false without any errors" do
        expect(form.expiry_date_in_the_past?).to be true
      end
    end
  end
end
