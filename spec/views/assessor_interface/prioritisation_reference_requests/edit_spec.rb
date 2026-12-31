# frozen_string_literal: true

require "rails_helper"

RSpec.describe "assessor_interface/prioritisation_reference_requests/edit.html.erb",
               type: :view do
  let(:application_form) do
    create(:application_form, :submitted, :with_assessment)
  end
  let(:assessment) { application_form.assessment }
  let(:current_staff) { create(:staff, :with_assess_permission) }
  let(:reference_trait) { :received }
  let(:prioritisation_reference_request) do
    create(
      :prioritisation_reference_request,
      :requested,
      :with_responses,
      reference_trait,
      assessment:,
    )
  end

  before do
    view.extend(Pundit::Authorization)
    view.default_form_builder = GOVUKDesignSystemFormBuilder::FormBuilder
    allow(view).to receive(:policy).with(
      [:assessor_interface, prioritisation_reference_request],
    ).and_return(
      AssessorInterface::PrioritisationReferenceRequestPolicy.new(
        current_staff,
        prioritisation_reference_request,
      ),
    )
    assign(:application_form, application_form)
    assign(:assessment, assessment)
    assign(:prioritisation_reference_request, prioritisation_reference_request)
    assign(
      :view_object,
      AssessorInterface::PrioritisationReferenceRequestViewObject.new(
        prioritisation_reference_request:,
      ),
    )
    assign(
      :form,
      AssessorInterface::RequestableReviewForm.new(
        requestable: prioritisation_reference_request,
      ),
    )
  end

  shared_examples "a reference title" do |title|
    it "shows #{title.inspect} in the heading and document title content" do
      render

      expect(Nokogiri.HTML(rendered).at_css("h1").text.strip).to eq(title)
      expect(view.content_for(:page_title)).to eq(title)
    end
  end

  %i[received expired].each do |reference_state|
    context "with a #{reference_state} reference" do
      let(:reference_trait) { reference_state }

      include_examples "a reference title", "Review reference"

      context "when the application is on hold" do
        before { create(:application_hold, application_form:) }

        include_examples "a reference title", "View reference"
      end

      context "when the prioritisation decision has been made" do
        before { assessment.update!(prioritisation_decision_at: Time.current) }

        include_examples "a reference title", "View reference"
      end
    end
  end

  context "with a pending reference" do
    let(:reference_trait) { :requested }

    include_examples "a reference title", "View reference"
  end

  context "with staff without update permission" do
    let(:current_staff) { create(:staff) }

    include_examples "a reference title", "View reference"
  end
end
