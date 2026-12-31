# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support English language providers", type: :request do
  describe "PATCH /support/english_language_providers/:id" do
    subject(:perform_request) do
      patch support_interface_english_language_provider_path(record),
            params: {
              english_language_provider: {
                other_information: "Example provider guidance",
              },
            },
            headers: request_headers
    end

    let(:staff) { create(:staff, :with_support_console_permission) }
    let(:record) { create(:english_language_provider) }
    let(:expected_changes) do
      { "other_information" => ["", "Example provider guidance"] }
    end

    it_behaves_like "an audited request"
  end
end
