# frozen_string_literal: true

module PageObjects
  module AssessorInterface
    class EditDraftUnlinkOneLogin < EditUnlinkOneLogin
      set_url "/assessor/applications/drafts/{reference}/unlink_one_login"

      element :back_link, ".govuk-back-link"
      element :cancel_link, "a", text: "Cancel", exact_text: true
      section :error_summary, GovukErrorSummary, ".govuk-error-summary"
    end
  end
end
