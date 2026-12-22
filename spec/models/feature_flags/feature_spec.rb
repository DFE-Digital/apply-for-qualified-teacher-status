# frozen_string_literal: true

require "rails_helper"

RSpec.describe FeatureFlags::Feature, type: :model do
  subject(:feature) do
    described_class.new(name: "example_audit_flag", active: false)
  end

  it_behaves_like "an audited record", active: true
end
