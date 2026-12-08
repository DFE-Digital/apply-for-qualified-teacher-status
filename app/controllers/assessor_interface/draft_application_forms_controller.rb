# frozen_string_literal: true

module AssessorInterface
  class DraftApplicationFormsController < BaseController
    before_action only: %i[index apply_filters clear_filters] do
      authorize %i[assessor_interface application_form]
    end

    def index
      @view_object = DraftApplicationFormsIndexViewObject.new(params:, session:)
    end

    def show
      authorize [:assessor_interface, application_form]
      @view_object = DraftApplicationFormViewObject.new(application_form:)
    end

    def timeline
      authorize [:assessor_interface, application_form]
      @timeline_events =
        application_form
          .timeline_events
          .includes(:assignee, :assessment_section, :note)
          .order(created_at: :desc)
    end

    def task
      authorize [:assessor_interface, application_form], :show?
      @view_object = DraftApplicationFormViewObject.new(application_form:)
      @task = @view_object.find_task!(params[:task])
    end

    def delete
      authorize [:assessor_interface, application_form], :destroy?
      @form = DeleteDraftApplicationForm.new(application_form:)
    end

    def destroy
      authorize [:assessor_interface, application_form], :destroy?
      @form =
        DeleteDraftApplicationForm.new(
          delete_form_params.merge(application_form:),
        )

      if @form.save
        if @form.confirm
          redirect_to assessor_interface_draft_application_forms_path,
                      flash: {
                        success: t(".success"),
                      }
        else
          redirect_to assessor_interface_draft_application_form_path(
                        application_form,
                      )
        end
      else
        render :delete, status: :unprocessable_entity
      end
    rescue DeleteDraftApplicationForm::InvalidState
      raise ActiveRecord::RecordNotFound
    end

    def edit_unlink_one_login
      authorize [:assessor_interface, application_form], :edit_unlink_one_login?
      @form = UnlinkOneLoginForm.new
    end

    def update_unlink_one_login
      authorize [:assessor_interface, application_form],
                :update_unlink_one_login?
      @form =
        UnlinkOneLoginForm.new(
          unlink_one_login_form_params.merge(
            teacher: application_form.teacher,
            user: current_staff,
          ),
        )

      if @form.save
        redirect_to assessor_interface_draft_application_form_path(
                      application_form,
                    )
      else
        render :edit_unlink_one_login, status: :unprocessable_entity
      end
    end

    def apply_filters
      session[:draft_filter_params] = params
        .require(:assessor_interface_draft_application_forms_filter_form)
        .permit(:email)
        .to_h
      redirect_to assessor_interface_draft_application_forms_path
    end

    def clear_filters
      session[:draft_filter_params] = {}
      redirect_to assessor_interface_draft_application_forms_path
    end

    private

    def delete_form_params
      params.require(:assessor_interface_delete_draft_application_form).permit(
        :confirm,
      )
    end

    def unlink_one_login_form_params
      params.require(:assessor_interface_unlink_one_login_form).permit(:confirm)
    end

    def application_form
      @application_form ||=
        ApplicationForm
          .draft_stage
          .where(submitted_at: nil)
          .includes(:teacher, region: :country)
          .find_by!(reference: params[:reference])
    end
  end
end
