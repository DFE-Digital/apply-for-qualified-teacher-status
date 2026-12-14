# frozen_string_literal: true

class AssessorInterface::DraftApplicationFormViewObject
  include ActionView::Helpers::TextHelper

  def initialize(application_form:)
    @application_form = application_form
  end

  def name
    [application_form.given_names, application_form.family_name].reject(
      &:blank?
    )
      .join(" ")
      .presence || "Not provided"
  end

  def days_until_deletion
    pluralize([application_form.days_until_expired, 0].max, "day")
  end

  def summary_rows(current_staff:)
    [
      [I18n.t("application_form.summary.name"), name],
      [
        I18n.t("application_form.summary.country"),
        CountryName.from_country(application_form.region.country),
      ],
      [
        I18n.t("application_form.summary.email"),
        application_form.teacher.email,
      ],
      [
        I18n.t("application_form.summary.gov_uk_one_login"),
        application_form.teacher.gov_one_id.present? ? "Linked" : "Unlinked",
        one_login_actions(current_staff),
      ],
      [
        I18n.t("application_form.summary.draft_created"),
        application_form.created_at.to_date.to_fs,
      ],
      [
        I18n.t("application_form.summary.days_until_deletion"),
        days_until_deletion,
      ],
      [
        I18n.t("application_form.summary.reference"),
        application_form.reference,
      ],
    ].map do |key, value, actions|
      { key: { text: key }, value: { text: value }, actions: }.compact
    end
  end

  def task_list_sections
    @task_list_sections ||=
      TeacherInterface::ApplicationFormTaskListViewObject
        .new(application_form:)
        .sections
        .map do |section|
          section.merge(
            items:
              section[:items].map do |item|
                item.merge(
                  link:
                    if item[:status] != "not_started"
                      Rails
                        .application
                        .routes
                        .url_helpers
                        .task_assessor_interface_draft_application_form_path(
                        application_form,
                        task: item[:key],
                      )
                    end,
                )
              end,
          )
        end
  end

  def find_task!(key)
    task_list_sections
      .flat_map { |section| section[:items] }
      .find do |item|
        item[:key].to_s == key && item[:status] != "not_started"
      end || raise(ActiveRecord::RecordNotFound)
  end

  def task_summary_partial(task)
    key = task[:key] == :other_england_work_history ? :work_history : task[:key]
    "shared/application_form/#{key}_summary"
  end

  def qualifications
    application_form.qualifications.order_by_user
  end

  def work_histories(task)
    scope = application_form.work_histories
    scope =
      if task[:key] == :other_england_work_history
        scope.other_england_educational_role
      else
        scope.teaching_role
      end
    scope.order_by_user
  end

  private

  attr_reader :application_form

  def one_login_actions(current_staff)
    unless application_form.teacher.gov_one_id.present? &&
             AssessorInterface::ApplicationFormPolicy.new(
               current_staff,
               application_form,
             ).edit_unlink_one_login?
      return
    end

    [
      {
        visually_hidden_text:
          I18n.t("application_form.summary.gov_uk_one_login"),
        href:
          Rails
            .application
            .routes
            .url_helpers
            .unlink_one_login_assessor_interface_draft_application_form_path(
            application_form,
          ),
      },
    ]
  end
end
