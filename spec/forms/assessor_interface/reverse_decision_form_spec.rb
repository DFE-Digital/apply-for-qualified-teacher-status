# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssessorInterface::ReverseDecisionForm, type: :model do
  subject(:form) { described_class.new(assessment:, user:, reverse:) }

  let(:assessment) { build(:assessment) }
  let(:user) { build(:staff) }
  let(:reverse) { "" }

  before { allow(RollbackAssessment).to receive(:call) }

  describe "#save" do
    it "rejects a blank answer without reversing the decision" do
      expect(form.save).to be false
      expect(form.errors[:reverse]).to include(
        "Select yes if you want to reverse this decision",
      )
      expect(RollbackAssessment).not_to have_received(:call)
    end

    context "when Yes is selected" do
      let(:reverse) { "true" }

      it "reverses the decision" do
        expect(form.save).to be true
        expect(RollbackAssessment).to have_received(:call).with(
          assessment:,
          user:,
        )
      end
    end

    context "when No is selected" do
      let(:reverse) { "false" }

      it "succeeds without reversing the decision" do
        expect(form.save).to be true
        expect(RollbackAssessment).not_to have_received(:call)
      end
    end
  end
end
