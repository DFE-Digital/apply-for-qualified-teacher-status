# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor staff administration", type: :request do
  describe "PATCH /assessor/staff/:id" do
    subject(:perform_request) do
      patch assessor_interface_staff_path(record),
            params: {
              staff: {
                assess_permission: true,
              },
            },
            headers: request_headers
    end

    let(:staff) { create(:staff, :with_manage_staff_permission) }
    let(:record) { create(:staff) }
    let(:expected_changes) { { "assess_permission" => [false, true] } }

    it_behaves_like "an audited request"
  end
end
