# frozen_string_literal: true

class AssessorInterface::DeleteDraftApplicationForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  attr_accessor :application_form
  attribute :confirm, :boolean

  validates :application_form, presence: true
  validates :confirm, inclusion: { in: [true, false] }

  def save
    return false if invalid?

    application_form.with_lock do
      unless application_form.draft_stage? && application_form.submitted_at.nil?
        raise InvalidState
      end

      DestroyApplicationForm.call(application_form:) if confirm
    end

    true
  end

  class InvalidState < StandardError
  end
end
