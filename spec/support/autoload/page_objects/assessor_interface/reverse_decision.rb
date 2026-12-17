# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class ReverseDecision < SitePrism::Page
      set_url "/assessor/applications/{reference}/assessments/{assessment_id}/rollback"

      section :error_summary, GovukErrorSummary, ".govuk-error-summary"

      section :form, "form" do
        element :question_legend, "fieldset legend h1"
        element :true_radio_item,
                "#assessor-interface-reverse-decision-form-reverse-true-field",
                visible: false
        element :false_radio_item,
                "#assessor-interface-reverse-decision-form-reverse-false-field",
                visible: false
        element :cancel_link, "a", text: "Cancel"
        element :submit_button, ".govuk-button:not(.govuk-button--secondary)"
      end

      def submit_yes
        form.true_radio_item.choose
        form.submit_button.click
      end

      def submit_no
        form.false_radio_item.choose
        form.submit_button.click
      end
    end
  end
end
