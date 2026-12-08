# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assessor Interface - Draft Applications", type: :request do
  let(:staff) { create(:staff) }
  let(:draft) do
    create(
      :application_form,
      teacher: create(:teacher, email: "draft-applicant@example.com"),
    )
  end

  before do
    FeatureFlags::FeatureFlag.activate(:sign_in_with_active_directory)
    sign_in(staff)
  end

  after { FeatureFlags::FeatureFlag.deactivate(:sign_in_with_active_directory) }

  describe "draft changes" do
    it "returns 404 without deleting a draft submitted after lookup but before locking" do
      staff.update!(withdraw_permission: true)
      allow(AssessorInterface::DeleteDraftApplicationForm).to receive(
        :new,
      ).and_wrap_original do |original, *args|
        form = original.call(*args)
        draft.update!(submitted_at: Time.current)
        form
      end

      delete assessor_interface_draft_application_form_path(draft),
             params: {
               assessor_interface_delete_draft_application_form: {
                 confirm: "true",
               },
             }

      expect(response).to have_http_status(:not_found)
      expect(draft.reload).to be_persisted
      expect(draft.submitted_at).to be_present
    end

    [
      %i[
        get
        delete_assessor_interface_draft_application_form_path
        withdraw_permission
        ok
      ],
      %i[
        delete
        assessor_interface_draft_application_form_path
        withdraw_permission
        found
      ],
      %i[
        get
        unlink_one_login_assessor_interface_draft_application_form_path
        assess_permission
        ok
      ],
      %i[
        post
        unlink_one_login_assessor_interface_draft_application_form_path
        assess_permission
        found
      ],
    ].each do |verb, route, permission, expected_status|
      context "for #{verb.upcase} #{route}" do
        let(:path) { public_send(route, draft) }
        let(:request_params) do
          if verb == :delete
            {
              assessor_interface_delete_draft_application_form: {
                confirm: "false",
              },
            }
          elsif verb == :post
            { assessor_interface_unlink_one_login_form: { confirm: "false" } }
          else
            {}
          end
        end

        it "allows staff with the existing permission" do
          staff.update!(permission => true)

          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(expected_status)
        end

        it "denies staff without the permission" do
          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(:forbidden)
        end

        it "denies archived staff even with the permission" do
          staff.update!(permission => true, :archived => true)

          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(:forbidden)
        end

        it "requires a signed-in staff member" do
          sign_out(staff)

          public_send(verb, path, params: request_params)

          expect(response).to redirect_to("/staff/auth/entra_id")
        end

        it "returns 404 after submission even while the stage remains draft" do
          staff.update!(permission => true)
          draft.update!(submitted_at: Time.current)

          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(:not_found)
          expect(draft.reload).to be_persisted
        end
      end
    end
  end

  describe "staff-only access" do
    [
      %i[get assessor_interface_draft_application_forms_path ok],
      %i[get assessor_interface_draft_application_form_path ok],
      %i[get timeline_assessor_interface_draft_application_form_path ok],
      %i[get task_assessor_interface_draft_application_form_path ok],
      %i[
        post
        filters_apply_assessor_interface_draft_application_forms_path
        found
      ],
      %i[
        get
        filters_clear_assessor_interface_draft_application_forms_path
        found
      ],
    ].each do |verb, route, expected_status|
      context "for #{route}" do
        let(:path) do
          if route == :task_assessor_interface_draft_application_form_path
            draft.update!(personal_information_status: "in_progress")
            public_send(route, draft, task: :personal_information)
          elsif route.in?(
                %i[
                  assessor_interface_draft_application_form_path
                  timeline_assessor_interface_draft_application_form_path
                ],
              )
            public_send(route, draft)
          else
            public_send(route)
          end
        end

        let(:request_params) do
          if verb == :post
            {
              assessor_interface_draft_application_forms_filter_form: {
                email: draft.teacher.email,
              },
            }
          else
            {}
          end
        end

        it "allows active staff without additional permissions" do
          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(expected_status)
        end

        it "requires a signed-in staff member" do
          sign_out(staff)

          public_send(verb, path, params: request_params)

          expect(response).to redirect_to("/staff/auth/entra_id")
        end

        it "denies archived staff" do
          staff.update!(archived: true)

          public_send(verb, path, params: request_params)

          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    describe "access after submission" do
      before { draft.update!(personal_information_status: "in_progress") }

      {
        show: :assessor_interface_draft_application_form_path,
        timeline: :timeline_assessor_interface_draft_application_form_path,
        task: :task_assessor_interface_draft_application_form_path,
      }.each do |page, route|
        it "returns 404 for the #{page} URL after submission even if the stage is still draft" do
          path =
            if page == :task
              public_send(route, draft, task: :personal_information)
            else
              public_send(route, draft)
            end

          get path
          expect(response).to have_http_status(:ok)

          draft.update!(submitted_at: Time.current)

          get path
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end
end
