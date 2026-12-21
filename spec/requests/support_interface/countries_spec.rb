# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support countries", type: :request do
  describe "PATCH /support/countries/:id" do
    subject(:perform_request) do
      patch support_interface_country_path(record),
            params: {
              support_interface_country_form: {
                eligibility_enabled: false,
                eligibility_route: "standard",
                has_regions: false,
              },
            },
            headers: request_headers
    end

    let(:staff) { create(:staff, :with_support_console_permission) }
    let(:record) { create(:country, :with_national_region) }
    let(:expected_changes) { { "eligibility_enabled" => [true, false] } }

    it_behaves_like "an audited request"
  end
end
