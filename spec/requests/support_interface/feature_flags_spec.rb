# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support feature flags", type: :request do
  describe "PATCH /support/features/feature_flags/:id/activate" do
    subject(:perform_request) do
      patch "/support/features/feature_flags/service_open/activate",
            headers: request_headers
    end

    let(:staff) { create(:staff, :with_support_console_permission) }
    let(:record) { FeatureFlags::Feature.find_by!(name: "service_open") }
    let(:expected_changes) { { "active" => [false, true] } }

    before { FeatureFlags::FeatureFlag.deactivate(:service_open) }

    it_behaves_like "an audited request"
  end
end
