# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor feedback exports", type: :request do
  subject(:export_feedback) do
    get assessor_interface_feedback_submissions_exports_path
  end

  let(:staff) { create(:staff, :with_support_console_permission) }

  before do
    FeatureFlags::FeatureFlag.activate(:sign_in_with_active_directory)
    sign_in(staff)
  end

  after { FeatureFlags::FeatureFlag.deactivate(:sign_in_with_active_directory) }

  it "audits the staff member and export type while returning the CSV" do
    expect { export_feedback }.to change(ExportAudit, :count).by(1)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/csv")
    expect(CSV.parse(response.body).first).to eq(
      FeedbackSubmissionsExportContent.csv_headers,
    )
    expect(ExportAudit.last).to have_attributes(
      exported_by: staff,
      export_type: "feedback_submissions",
      filter_params: {
      },
    )
  end

  it "audits the raw feedback filters" do
    post filters_apply_assessor_interface_feedback_submissions_path,
         params: {
           assessor_interface_feedback_submission_filter_form: {
             "submitted_at_after(1i)" => "2024",
             "submitted_at_after(2i)" => "01",
             "submitted_at_after(3i)" => "10",
             "submitted_at_before(1i)" => "2024",
             "submitted_at_before(2i)" => "01",
             "submitted_at_before(3i)" => "20",
           },
         }
    expect(response).to redirect_to(
      assessor_interface_feedback_submissions_path,
    )

    export_feedback

    expect(response).to have_http_status(:ok)
    expect(ExportAudit.last.filter_params).to eq(
      "submitted_at_after(1i)" => "2024",
      "submitted_at_after(2i)" => "01",
      "submitted_at_after(3i)" => "10",
      "submitted_at_before(1i)" => "2024",
      "submitted_at_before(2i)" => "01",
      "submitted_at_before(3i)" => "20",
    )
  end

  it "does not audit a request denied by the existing permission" do
    staff.update!(support_console_permission: false)

    expect { export_feedback }.not_to change(ExportAudit, :count)

    expect(response).to have_http_status(:forbidden)
  end

  it "does not audit an unauthenticated request" do
    sign_out(staff)

    expect { export_feedback }.not_to change(ExportAudit, :count)

    expect(response).to redirect_to("/staff/auth/entra_id")
  end
end
