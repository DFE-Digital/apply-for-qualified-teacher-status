# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor Interface - Reverse Decision", type: :request do
  let(:signed_in_staff) { create(:staff, :with_reverse_decision_permission) }
  let(:assessment) { create(:assessment, :decline, application_form:) }
  let(:application_path) do
    "/assessor/applications/#{application_form.reference}"
  end

  before { sign_in(signed_in_staff) }

  describe "GET /assessor/applications/:reference/assessments/:assessment_id/rollback" do
    subject(:get_rollback) do
      get "#{application_path}/assessments/#{assessment.id}/rollback"
    end

    context "when a decision review is pending" do
      let(:application_form) do
        create(:application_form, :declined_with_decision_review_received)
      end

      it "redirects to the application page" do
        get_rollback

        expect(response).to redirect_to(application_path)
      end
    end

    context "when no decision review is pending" do
      let(:application_form) { create(:application_form, :declined) }

      it "allows access" do
        get_rollback

        expect(response).to have_http_status(:ok)
      end
    end

    context "when the assessment cannot be rolled back" do
      let(:application_form) do
        create(:application_form, :assessment_in_progress)
      end
      let(:assessment) { create(:assessment, :unknown, application_form:) }

      it "redirects to the application page" do
        get_rollback

        expect(response).to redirect_to(application_path)
      end
    end
  end

  describe "DELETE /assessor/applications/:reference/assessments/:assessment_id" do
    subject(:delete_assessment) do
      delete "#{application_path}/assessments/#{assessment.id}",
             params: {
               assessor_interface_reverse_decision_form: {
                 reverse: "true",
               },
             }
    end

    context "when a decision review is pending" do
      let(:application_form) do
        create(:application_form, :declined_with_decision_review_received)
      end

      it "redirects without reversing the decision" do
        delete_assessment

        expect(response).to redirect_to(application_path)
        expect(assessment.reload).to be_decline
        expect(application_form.reload.declined_at).to be_present
      end
    end

    context "when no decision review is pending" do
      let(:application_form) { create(:application_form, :declined) }

      it "reverses the decision and redirects to the application page" do
        delete_assessment

        expect(response).to redirect_to(application_path)
        expect(assessment.reload).to be_unknown
        expect(application_form.reload.declined_at).to be_nil
      end
    end

    context "when the assessment cannot be rolled back" do
      let(:application_form) do
        create(:application_form, :assessment_in_progress)
      end
      let(:assessment) { create(:assessment, :unknown, application_form:) }

      it "redirects to the application page without rolling back" do
        delete_assessment

        expect(response).to redirect_to(application_path)
        expect(assessment.reload).to be_unknown
      end
    end
  end
end
