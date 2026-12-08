# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class ReverseDecision < SitePrism::Page
      set_url "/assessor/applications/{reference}/assessments/{assessment_id}/rollback"

      section :error_summary, GovukErrorSummary, ".govuk-error-summary"

      section :form, "form" do
        sections :reverse_radio_items, GovukRadioItem, ".govuk-radios__item"
        element :cancel_link, "a", text: "Cancel"
        element :submit_button, ".govuk-button:not(.govuk-button--secondary)"
      end
    end
  end
end
