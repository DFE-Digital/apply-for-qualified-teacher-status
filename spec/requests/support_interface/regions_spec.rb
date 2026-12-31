# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support regions", type: :request do
  describe "PATCH /support/regions/:id" do
    subject(:perform_request) do
      patch support_interface_region_path(record),
            params: {
              support_interface_region_form:
                SupportInterface::RegionForm
                  .for_existing_region(record)
                  .attributes
                  .merge(other_information: "Example regional guidance"),
            },
            headers: request_headers
    end

    let(:staff) { create(:staff, :with_support_console_permission) }
    let(:record) { create(:region) }
    let(:expected_changes) do
      { "other_information" => ["", "Example regional guidance"] }
    end

    it_behaves_like "an audited request"
  end
end
