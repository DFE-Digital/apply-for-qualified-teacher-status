# frozen_string_literal: true

require "rails_helper"

RSpec.describe SanitizeDates do
  subject(:sanitizer) { Object.new.extend(described_class) }

  it "does not mutate invalid input or replace it with defaults" do
    date = { 1 => 200, 2 => 13, 3 => 40 }.freeze

    expect(sanitizer.sanitize_date(date)).to be_nil
  end

  it "rejects dates that would otherwise roll into the following month" do
    expect(sanitizer.sanitize_date({ 1 => 2025, 2 => 2, 3 => 30 })).to be_nil
  end

  it "clears incomplete and blank dates" do
    expect(sanitizer.sanitize_date({ 1 => 2025, 2 => nil, 3 => 1 })).to be_nil
    expect(sanitizer.sanitize_date(nil)).to be_nil
  end

  it "clears dates with negative months or days" do
    expect(sanitizer.sanitize_date({ 1 => 2025, 2 => -1, 3 => 1 })).to be_nil
    expect(sanitizer.sanitize_date({ 1 => 2025, 2 => 2, 3 => -1 })).to be_nil
  end

  it "preserves valid calendar dates without imposing age or future limits" do
    [Date.new(1800, 7, 23), 2.years.from_now.to_date].each do |date|
      expect(
        sanitizer.sanitize_date(
          { 1 => date.year, 2 => date.month, 3 => date.day },
        ),
      ).to eq(date)
      expect(sanitizer.sanitize_date(date)).to eq(date)
    end
  end
end
