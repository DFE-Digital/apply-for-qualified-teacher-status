# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor viewing applicant draft tasks", type: :system do
  let(:draft) do
    create(
      :application_form,
      region: create(:region, :in_country, country_code: "FR"),
      given_names: "Example",
      personal_information_status: "in_progress",
      age_range_min: 5,
      age_range_max: 11,
      age_range_status: "completed",
      needs_work_history: true,
      needs_written_statement: true,
      needs_registration_number: true,
    )
  end

  before { given_i_am_authorized_as_a_user(create(:staff)) }

  it "opens partial and completed answers as read-only and returns to the draft" do
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    when_i_open_the_task("Enter your personal information")
    then_i_see_the_read_only_task("Enter your personal information")
    then_i_see_the_answer("Given names", "Example")
    then_i_see_the_answer("Surname", "Not provided")
    then_i_see_the_answer("Date of birth", "Not provided")

    when_i_return_to_the_task_list
    when_i_open_the_task("Enter the age range you can teach")
    then_i_see_the_read_only_task("Enter the age range you can teach")
    then_i_see_the_answer("Minimum age", "5")
    then_i_see_the_answer("Maximum age", "11")
  end

  it "shows a partially entered qualification and its uploaded document" do
    given_a_partial_qualification_with_a_document
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    when_i_open_the_task("Add your teaching qualifications")
    then_i_see_the_read_only_task("Add your teaching qualifications")
    then_i_see_the_answer("Name of institution", "Not provided")
    then_i_see_the_answer("Part of your bachelor’s degree?", "Not provided")
    then_i_see_a_link_to_the_uploaded_document
  end

  it "shows a partially entered work history without editing controls" do
    given_a_partial_work_history
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    when_i_open_the_task("Add your work history")
    then_i_see_the_read_only_task("Add your work history")
    then_i_see_the_answer("School name", "Example School")
    then_i_see_the_answer("Role start date", "Not provided")
    then_i_see_the_answer("Months in this role", "Not provided")
  end

  [true, false].each do |has_experience|
    it "shows only the other England work history answer when it is #{has_experience ? "Yes" : "No"} and no records exist" do
      given_other_england_work_history_without_records(has_experience:)
      when_i_visit_the(
        :assessor_draft_application_page,
        reference: draft.reference,
      )
      when_i_open_the_task("Add other work experience in England")
      then_i_see_the_answer(
        "Do you have other educational work experience in England that meets our criteria?",
        has_experience ? "Yes" : "No",
      )
      expect(
        assessor_draft_application_task_page.main_content.text,
      ).not_to include("Not provided")
    end
  end

  it "opens the passport, recognition, subjects and other England work tasks" do
    given_the_region_specific_tasks_are_started
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )

    [
      "Upload your passport",
      "Enter the subjects you can teach",
      "Enter your teacher reference number",
      "Provide your written statement",
      "Add other work experience in England",
    ].each do |title|
      when_i_open_the_task(title)
      then_i_see_the_read_only_task(title)
      when_i_return_to_the_task_list
    end
  end

  it "preserves upload errors without making suspect documents clickable" do
    given_an_identity_document_has_a_scan_error
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    then_i_see_the_task_status("Upload your identity document", "Error")
    when_i_open_the_task("Upload your identity document")
    then_i_see_the_read_only_task("Upload your identity document")
    expect(assessor_draft_application_task_page).to have_no_upload_links
    expect(assessor_draft_application_task_page.main_content.text).to include(
      "example-identity.pdf",
    )
  end

  private

  def given_other_england_work_history_without_records(has_experience:)
    draft.update!(
      includes_prioritisation_features: true,
      work_history_status: "completed",
      other_england_work_history_status:
        has_experience ? "in_progress" : "completed",
      has_other_england_work_history: has_experience,
    )
  end

  def given_the_region_specific_tasks_are_started
    draft.update!(
      requires_passport_as_identity_proof: true,
      passport_document_status: "in_progress",
      subjects_status: "completed",
      subjects: ["Mathematics"],
      registration_number_status: "completed",
      registration_number: "Example-reference",
      written_statement_status: "completed",
      written_statement_confirmation: true,
      teaching_authority_provides_written_statement: true,
      includes_prioritisation_features: true,
      work_history_status: "completed",
      other_england_work_history_status: "in_progress",
      has_other_england_work_history: true,
    )
    create(
      :work_history,
      :other_england_role,
      application_form: draft,
      school_name: "Example College",
    )
  end

  def given_an_identity_document_has_a_scan_error
    create(
      :upload,
      :suspect,
      document: draft.identification_document,
      filename: "example-identity.pdf",
    )
    draft.update!(identification_document_status: "error")
  end

  def given_a_partial_qualification_with_a_document
    qualification =
      create(
        :qualification,
        application_form: draft,
        title: "Example teaching qualification",
      )
    @upload =
      create(
        :upload,
        :clean,
        document: qualification.certificate_document,
        filename: "example-certificate.pdf",
      )
    draft.update!(qualifications_status: "in_progress")
  end

  def given_a_partial_work_history
    create(
      :work_history,
      application_form: draft,
      school_name: "Example School",
    )
    draft.update!(work_history_status: "in_progress", has_work_history: true)
  end

  def when_i_open_the_task(title)
    assessor_draft_application_page.open_task(title)
  end

  def when_i_return_to_the_task_list
    assessor_draft_application_task_page.back_link.click
    then_i_see_the(:assessor_draft_application_page, reference: draft.reference)
    expect(assessor_draft_application_page.task_list_heading.text).to eq(
      "Applicant task list",
    )
  end

  def then_i_see_the_task_status(title, status)
    expect(assessor_draft_application_page.task(title).status_tag.text).to eq(
      status,
    )
  end

  def then_i_see_the_read_only_task(title)
    expect(assessor_draft_application_task_page.caption.text).to eq(
      "Draft application",
    )
    expect(assessor_draft_application_task_page.heading.text).to eq(title)
    expect(assessor_draft_application_task_page).to have_no_change_links
    expect(assessor_draft_application_task_page).to have_no_form_controls
    expect(assessor_draft_application_task_page).to have_back_link
  end

  def then_i_see_the_answer(key, value)
    expect(assessor_draft_application_task_page.value_for(key)).to eq(value)
  end

  def then_i_see_a_link_to_the_uploaded_document
    link = assessor_draft_application_task_page.upload_links.first
    expect(link.text).to include("example-certificate.pdf")
    expect(link[:href]).to end_with(
      assessor_interface_application_form_document_upload_path(
        @upload.document,
        @upload,
      ),
    )
  end
end
