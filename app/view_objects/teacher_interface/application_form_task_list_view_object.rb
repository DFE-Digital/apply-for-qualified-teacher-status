# frozen_string_literal: true

class TeacherInterface::ApplicationFormTaskListViewObject
  def initialize(application_form:)
    @application_form = application_form
  end

  def sections
    [
      section(
        :about_you,
        [
          :personal_information,
          if application_form.requires_passport_as_identity_proof?
            :passport_document
          else
            :identification_document
          end,
        ],
      ),
      section(:qualifications, %i[qualifications age_range subjects]),
      unless application_form.created_under_old_regulations?
        section(:english_language, %i[english_language])
      end,
      if application_form.needs_work_history
        section(
          :work_history,
          [
            :work_history,
            if application_form.includes_prioritisation_features &&
                 application_form.work_history_status_completed?
              :other_england_work_history
            end,
          ].compact,
        )
      end,
      if application_form.needs_written_statement ||
           application_form.needs_registration_number
        section(
          :proof_of_recognition,
          [
            (
              :registration_number if application_form.needs_registration_number
            ),
            application_form.needs_written_statement ? :written_statement : nil,
          ].compact,
        )
      end,
    ].compact
  end

  private

  attr_reader :application_form

  def section(key, item_keys)
    {
      title: I18n.t("application_form.tasks.sections.#{key}"),
      items:
        item_keys.map do |item_key|
          {
            key: item_key,
            name: item_name(item_key),
            status: application_form.public_send("#{item_key}_status"),
          }
        end,
    }
  end

  def item_name(key)
    if key == :written_statement
      action =
        if application_form.teaching_authority_provides_written_statement
          "provide"
        else
          "upload"
        end
      I18n.t("application_form.tasks.items.written_statement.#{action}")
    else
      I18n.t("application_form.tasks.items.#{key}")
    end
  end
end
