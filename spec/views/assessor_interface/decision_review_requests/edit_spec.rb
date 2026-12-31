# frozen_string_literal: true

require "rails_helper"

RSpec.describe "assessor_interface/decision_review_requests/edit.html.erb",
               type: :view do
  let(:application_form) do
    create(:application_form, :submitted, :with_assessment)
  end
  let(:assessment) { application_form.assessment }
  let(:current_staff) { create(:staff, :with_reverse_decision_permission) }
  let(:reviewed_at) { nil }
  let(:decision_review_request) do
    create(
      :received_decision_review_request,
      assessment:,
      reviewed_at:,
      has_supporting_documents: false,
    )
  end

  before do
    view.extend(Pundit::Authorization)
    view.default_form_builder = GOVUKDesignSystemFormBuilder::FormBuilder
    allow(view).to receive(:policy).with(
      [:assessor_interface, decision_review_request],
    ).and_return(
      AssessorInterface::DecisionReviewRequestPolicy.new(
        current_staff,
        decision_review_request,
      ),
    )
    assign(:application_form, application_form)
    assign(:assessment, assessment)
    assign(:decision_review_request, decision_review_request)
    assign(
      :form,
      AssessorInterface::DecisionReviewRequestReviewForm.new(
        decision_review_request:,
      ),
    )
  end

  shared_examples "a decision review title" do |title|
    it "shows #{title.inspect} in the heading and document title content" do
      render

      expect(Nokogiri.HTML(rendered).at_css("h1").text.strip).to eq(title)
      expect(view.content_for(:page_title)).to eq(title)
    end
  end

  context "with an editable request" do
    include_examples "a decision review title",
                     "Review request for decision review"
  end

  context "with an already-reviewed request" do
    let(:reviewed_at) { Time.current }

    include_examples "a decision review title",
                     "View request for decision review"
  end

  context "with staff without reverse-decision permission" do
    let(:current_staff) { create(:staff, :with_assess_permission) }

    include_examples "a decision review title",
                     "View request for decision review"
  end
end
