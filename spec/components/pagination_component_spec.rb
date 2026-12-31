# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pagination::Component, type: :component do
  subject(:component) { render_inline(described_class.new(pagy:)) }

  let(:pagy) do
    Pagy.new(
      count:,
      page:,
      request: {
        base_url: "http://example.com",
        path: "/assessor/applications",
        params: {
        },
      },
    )
  end
  let(:count) { 100 }
  let(:page) { 1 }

  context "with multiple pages of results on the first page" do
    it "renders the summary text above the pagination controls" do
      expect(component.at_css("p.govuk-body").text.strip).to eq(
        "Showing 1 to 20 of 100 total results",
      )
      expect(component.at_css("nav.govuk-pagination")).to be_present
      expect(
        component.to_html.index("Showing 1 to 20 of 100 total results"),
      ).to be < component.to_html.index("govuk-pagination")
    end
  end

  context "with multiple pages of results on the last partial page" do
    let(:count) { 25 }
    let(:page) { 2 }

    it "renders the partial page range and pagination controls" do
      expect(component.at_css("p.govuk-body").text.strip).to eq(
        "Showing 21 to 25 of 25 total results",
      )
      expect(component.at_css("nav.govuk-pagination")).to be_present
    end
  end

  context "with a single page of multiple results" do
    let(:count) { 5 }

    it "renders the summary text without pagination controls" do
      expect(component.at_css("p.govuk-body").text.strip).to eq(
        "Showing 1 to 5 of 5 total results",
      )
      expect(component.at_css("nav.govuk-pagination")).to be_nil
    end
  end

  context "with a single result" do
    let(:count) { 1 }

    it "renders singular summary text without pagination controls" do
      expect(component.at_css("p.govuk-body").text.strip).to eq(
        "Showing 1 to 1 of 1 total result",
      )
      expect(component.at_css("nav.govuk-pagination")).to be_nil
    end
  end

  context "with zero results" do
    let(:count) { 0 }

    it "does not render any content" do
      expect(component.text).to be_empty
    end
  end

  context "with an overflowed empty page" do
    let(:count) { 25 }
    let(:page) { 99 }

    it "does not render any content" do
      expect(component.text).to be_empty
    end
  end

  context "when pagy is nil" do
    let(:pagy) { nil }

    it "does not render any content" do
      expect(component.text).to be_empty
    end
  end
end
