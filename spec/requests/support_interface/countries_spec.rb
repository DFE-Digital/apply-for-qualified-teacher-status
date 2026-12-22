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

    context "when removing a region" do
      let(:record) { create(:country) }
      let!(:region) { create(:region, country: record) }
      let(:request_headers) { { "REMOTE_ADDR" => "192.0.2.10" } }

      before { sign_in(staff) }

      it "keeps the deleted region's audit in the country's history" do
        perform_request

        expect(response).to redirect_to(support_interface_countries_path)
        expect(Region.exists?(region.id)).to be false

        audit =
          record.associated_audits.find_by!(
            auditable_type: "Region",
            auditable_id: region.id,
            action: "destroy",
          )

        expect(audit).to have_attributes(
          associated: record,
          user: staff,
          request_uuid: response.request.request_id,
          remote_address: "192.0.2.10",
        )
        expect(audit.audited_changes).to include("name" => region.name)
        expect(record.own_and_associated_audits).to include(
          record.audits.last,
          audit,
        )
      end
    end
  end
end
