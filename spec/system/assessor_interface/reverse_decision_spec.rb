# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor reverse decision", type: :system do
  before { given_there_is_an_application_form }

  it "checks manage applications permission" do
    given_i_am_authorized_as_a_user(assessor)

    when_i_visit_the(
      :assessor_reverse_decision_page,
      reference:,
      assessment_id:,
    )
    then_i_see_the_forbidden_page
  end

  it "allows reversing a decision" do
    given_i_am_authorized_as_a_user(manager)

    when_i_visit_the(:assessor_application_page, reference:)
    then_i_see_the(:assessor_application_page)
    and_i_see_the_reverse_decision_link

    when_i_click_on_reverse_decision
    then_i_see_the(:assessor_reverse_decision_page, reference:, assessment_id:)

    when_i_choose_to_reverse_the_decision
    then_i_see_the(:assessor_application_page, reference:)
    and_the_decision_is_reversed
    and_i_do_not_see_the_reverse_decision_task
  end

  it "requires an answer before continuing" do
    given_i_am_authorized_as_a_user(manager)
    when_i_visit_the(
      :assessor_reverse_decision_page,
      reference:,
      assessment_id:,
    )
    then_neither_radio_option_is_selected

    when_i_submit_without_selecting_an_option
    then_i_see_the_missing_answer_error
    and_the_decision_is_not_reversed
  end

  it "returns to the application without reversing when No is selected" do
    given_i_am_authorized_as_a_user(manager)
    when_i_visit_the(
      :assessor_reverse_decision_page,
      reference:,
      assessment_id:,
    )

    when_i_choose_not_to_reverse_the_decision
    then_i_see_the(:assessor_application_page, reference:)
    and_the_decision_is_not_reversed
  end

  it "returns to the application without reversing when cancelled" do
    given_i_am_authorized_as_a_user(manager)
    when_i_visit_the(
      :assessor_reverse_decision_page,
      reference:,
      assessment_id:,
    )

    when_i_cancel_the_reversal
    then_i_see_the(:assessor_application_page, reference:)
    and_the_decision_is_not_reversed
  end

  def given_there_is_an_application_form
    application_form
    assessment
  end

  def and_i_see_the_reverse_decision_link
    expect(assessor_application_page.task_lists.last).to have_content(
      "Reverse decision",
    )
  end

  def when_i_click_on_reverse_decision
    assessor_application_page.task_lists.last.click_on("Reverse decision")
  end

  def when_i_choose_to_reverse_the_decision
    assessor_reverse_decision_page.submit_yes
  end

  def when_i_choose_not_to_reverse_the_decision
    assessor_reverse_decision_page.submit_no
  end

  def when_i_submit_without_selecting_an_option
    assessor_reverse_decision_page.form.submit_button.click
  end

  def when_i_cancel_the_reversal
    assessor_reverse_decision_page.form.cancel_link.click
  end

  def then_neither_radio_option_is_selected
    expect(
      assessor_reverse_decision_page.form.true_radio_item,
    ).not_to be_checked
    expect(
      assessor_reverse_decision_page.form.false_radio_item,
    ).not_to be_checked
  end

  def then_i_see_the_missing_answer_error
    expect(assessor_reverse_decision_page.error_summary).to have_content(
      "Select yes if you want to reverse this decision",
    )
  end

  def and_the_decision_is_reversed
    expect(application_form.reload.declined_at).to be_nil
    expect(assessment.reload).to be_unknown
  end

  def and_i_do_not_see_the_reverse_decision_task
    expect(assessor_application_page).not_to have_content("Reverse decision")
  end

  def and_the_decision_is_not_reversed
    expect(application_form.reload.declined_at).to be_present
    expect(assessment.reload).to be_decline
  end

  def application_form
    @application_form ||=
      create(:application_form, :declined, :with_personal_information)
  end

  delegate :reference, to: :application_form

  def assessment
    @assessment ||= create(:assessment, :decline, application_form:)
  end

  delegate :id, to: :assessment, prefix: true

  def assessor
    create(:staff, :with_assess_permission)
  end

  def manager
    create(:staff, :with_reverse_decision_permission)
  end
end
