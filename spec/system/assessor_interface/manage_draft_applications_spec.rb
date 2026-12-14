# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor managing draft applications", type: :system do
  let(:staff) do
    create(:staff, :with_assess_permission, :with_withdraw_permission)
  end
  let(:draft) do
    create(
      :application_form,
      teacher: create(:teacher, gov_one_id: "example-one-login-subject"),
    )
  end

  before { given_i_am_authorized_as_a_user(staff) }

  it "deletes a confirmed draft and returns to the list with a success banner" do
    given_another_draft_exists
    when_i_open_the_delete_confirmation
    then_i_see_the_deletion_warning
    when_i_continue_without_selecting_deletion
    then_i_see_the_deletion_validation_error

    when_i_confirm_deletion
    then_i_see_the_remaining_drafts_and_success
  end

  it "returns to the draft without deleting it when No is selected" do
    when_i_open_the_delete_confirmation
    when_i_continue_without_selecting_deletion
    then_i_see_the_deletion_validation_error

    when_i_decline_deletion
    then_the_draft_is_unchanged
  end

  it "unlinks One Login and shows who unlinked it and when in the draft history" do
    when_i_open_the_unlink_confirmation
    when_i_continue_without_selecting_unlinking
    then_i_see_the_unlink_validation_error

    when_i_confirm_unlinking
    then_one_login_is_unlinked

    when_i_open_the_draft_history
    then_i_see_the_unlink_event
  end

  it "keeps One Login linked when No is selected" do
    when_i_open_the_unlink_confirmation
    when_i_continue_without_selecting_unlinking
    then_i_see_the_unlink_validation_error

    when_i_decline_unlinking
    then_the_draft_is_unchanged
    and_no_unlink_event_is_recorded
  end

  private

  def given_another_draft_exists
    @other_draft =
      create(
        :application_form,
        teacher: create(:teacher, email: "remaining-draft@example.com"),
      )
  end

  def when_i_open_the_delete_confirmation
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    assessor_draft_application_page.open_delete_confirmation
    then_i_see_the(
      :assessor_delete_draft_application_page,
      reference: draft.reference,
    )
  end

  def then_i_see_the_deletion_warning
    expect(assessor_delete_draft_application_page.heading.text).to eq(
      "Are you sure you want to delete this draft application?",
    )
    expect(assessor_delete_draft_application_page.explanation.text).to eq(
      "The applicant will need to create a new application if they want to apply for QTS. " \
        "Deleting the draft application cannot be undone. The applicant will not be notified.",
    )
  end

  def when_i_confirm_deletion
    assessor_delete_draft_application_page.form.true_radio_item.click
    assessor_delete_draft_application_page.form.submit_button.click
  end

  def when_i_continue_without_selecting_deletion
    assessor_delete_draft_application_page.form.submit_button.click
  end

  def then_i_see_the_deletion_validation_error
    then_i_see_the(
      :assessor_delete_draft_application_page,
      reference: draft.reference,
    )
    expect(
      assessor_delete_draft_application_page.error_summary.body.text,
    ).to include("Select if you want to delete this draft application")
    expect(draft.reload).to be_persisted
  end

  def when_i_decline_deletion
    assessor_delete_draft_application_page.form.false_radio_item.click
    assessor_delete_draft_application_page.form.submit_button.click
  end

  def then_i_see_the_remaining_drafts_and_success
    then_i_see_the(:assessor_draft_applications_page)
    expect(assessor_draft_applications_page.success_banner.text).to include(
      "Success",
      "Draft application deleted.",
    )
    expect(
      assessor_draft_applications_page.search_results.map do |result|
        result.email.text
      end,
    ).to eq([@other_draft.teacher.email])
    expect(ApplicationForm.exists?(draft.id)).to be false
  end

  def then_the_draft_is_unchanged
    then_i_see_the(:assessor_draft_application_page, reference: draft.reference)
    expect(draft.reload).to be_persisted
    expect(assessor_draft_application_page.one_login_row.value.text).to eq(
      "Linked",
    )
  end

  def when_i_open_the_unlink_confirmation
    when_i_visit_the(
      :assessor_draft_application_page,
      reference: draft.reference,
    )
    assessor_draft_application_page.open_unlink_one_login
    then_i_see_the(
      :assessor_edit_draft_unlink_one_login_page,
      reference: draft.reference,
    )
  end

  def when_i_open_the_draft_history
    assessor_draft_application_page.open_history
  end

  def when_i_continue_without_selecting_unlinking
    assessor_edit_draft_unlink_one_login_page.form.submit_button.click
  end

  def then_i_see_the_unlink_validation_error
    then_i_see_the(
      :assessor_edit_draft_unlink_one_login_page,
      reference: draft.reference,
    )
    expect(
      assessor_edit_draft_unlink_one_login_page.error_summary.body.text,
    ).to include(
      "Select yes if you want to unlink GOV.UK One Login from this application",
    )
    expect(draft.teacher.reload.gov_one_id).to eq("example-one-login-subject")
    and_no_unlink_event_is_recorded
  end

  def when_i_confirm_unlinking
    assessor_edit_draft_unlink_one_login_page.form.true_radio_item.click
    assessor_edit_draft_unlink_one_login_page.form.submit_button.click
  end

  def when_i_decline_unlinking
    assessor_edit_draft_unlink_one_login_page.form.false_radio_item.click
    assessor_edit_draft_unlink_one_login_page.form.submit_button.click
  end

  def then_one_login_is_unlinked
    then_i_see_the(:assessor_draft_application_page, reference: draft.reference)
    expect(assessor_draft_application_page.one_login_row.value.text).to eq(
      "Unlinked",
    )
    expect(assessor_draft_application_page.one_login_row).to have_no_actions
  end

  def and_no_unlink_event_is_recorded
    expect(draft.timeline_events.applicant_one_login_unlinked).to be_empty
  end

  def then_i_see_the_unlink_event
    event = draft.timeline_events.applicant_one_login_unlinked.sole
    item = assessor_timeline_page.timeline_items.first
    expect(item.heading.text).to eq("GOV.UK One Login unlinked")
    expect(item.byline.text).to eq("by #{staff.name}")
    expect(item.date.text).to eq(event.created_at.localtime.to_fs.squish)
    expect(event.creator).to eq(staff)
  end
end
