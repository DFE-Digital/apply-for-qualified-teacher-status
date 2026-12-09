# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class DraftApplicationTask < SitePrism::Page
      set_url "/assessor/applications/drafts/{reference}/tasks/{task}"

      element :caption, ".govuk-caption-xl"
      element :heading, "h1"
      element :back_link, ".govuk-back-link"
      element :main_content, "main"
      sections :summary_lists, GovukSummaryList, ".govuk-summary-list"
      elements :upload_links, "main a[target='_blank']"
      elements :change_links, "main a", text: "Change", exact_text: true
      elements :form_controls,
               "main input, main textarea, main select, main button"

      def value_for(key)
        summary_lists
          .flat_map(&:rows)
          .find { |row| row.key.text == key }
          .value
          .text
      end
    end
  end
end
