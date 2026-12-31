# frozen_string_literal: true

RSpec.shared_examples "an audited request" do
  let(:request_headers) { { "REMOTE_ADDR" => "192.0.2.10" } }

  before { sign_in(staff) }

  it "records the staff member, request ID, IP address and changes" do
    perform_request

    expect(response).to have_http_status(:redirect)
    expect(record.audits.last).to have_attributes(
      user: staff,
      request_uuid: response.request.request_id,
      remote_address: "192.0.2.10",
      audited_changes: expected_changes,
    )
  end
end
