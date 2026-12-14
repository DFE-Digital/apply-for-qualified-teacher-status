# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class DraftApplication < SitePrism::Page
      set_url "/assessor/applications/drafts/{reference}"

      section :header, PageHeader, "body"
      element :back_link, ".govuk-back-link"
      element :main_content, "main"
      element :heading, "h1"
      element :overview_heading, "#app-application-overview h2"
      element :task_list_heading, "#app-applicant-task-list h2"
      sections :task_lists,
               GovukTaskList,
               "#app-applicant-task-list .govuk-task-list"
      section :summary_list,
              GovukSummaryList,
              "#app-application-overview .govuk-summary-list"
      elements :change_links, "main a", text: "Change", exact_text: true
      elements :delete_controls,
               "main a, main button",
               text: "Delete application"

      def task(title)
        task_lists
          .flat_map(&:items)
          .find { |item| item.name_and_hint.text == title }
      end

      def open_task(title)
        task(title).name_and_hint.link.click
      end

      def open_delete_confirmation
        delete_controls.first.click
      end

      def open_unlink_one_login
        one_login_row.actions.link.click
      end

      def one_login_row
        summary_list.find_row(key: "GOV.UK One Login")
      end

      def open_history
        summary_list.find_row(key: "Application history").value.click_link
      end
    end
  end
end
