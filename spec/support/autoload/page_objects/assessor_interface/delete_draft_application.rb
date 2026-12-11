# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class DeleteDraftApplication < SitePrism::Page
      set_url "/assessor/applications/drafts/{reference}/delete"
      set_url_matcher "/assessor/applications/drafts/{reference}{/action}"

      element :heading, "h1"
      element :explanation, ".govuk-hint"
      element :back_link, ".govuk-back-link"
      section :error_summary, GovukErrorSummary, ".govuk-error-summary"

      section :form, "form" do
        element :true_radio_item, "input[value=true]", visible: false
        element :false_radio_item, "input[value=false]", visible: false
        element :submit_button, ".govuk-button"
      end
    end
  end
end
