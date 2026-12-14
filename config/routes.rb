# frozen_string_literal: true

Rails.application.routes.draw do
  scope via: :all do
    get "/403", to: "errors#forbidden"
    get "/404", to: "errors#not_found"
    get "/422", to: "errors#unprocessable_entity"
    get "/429", to: "errors#too_many_requests"
    get "/500", to: "errors#internal_server_error"
  end

  namespace :assessor_interface, path: "/assessor" do
    root to: redirect("/assessor/applications")

    resources :feedback_submissions, path: "feedback", only: %i[index show] do
      collection do
        post "filters/apply", to: "feedback_submissions#apply_filters"
        get "filters/clear", to: "feedback_submissions#clear_filters"
      end
    end
    resources :feedback_submissions_exports,
              path: "feedback-export",
              only: %i[index]

    resources :service_level_agreements,
              path: "service-level-agreements",
              only: %i[index] do
      collection do
        get "totals", to: "service_level_agreements#totals"

        post "filters/apply", to: "service_level_agreements#apply_filters"
        get "filters/clear", to: "service_level_agreements#clear_filters"
      end
    end

    resources :staff, only: %i[index edit update] do
      member do
        get "archive", to: "staff#edit_archive"
        post "archive", to: "staff#update_archive"

        get "unarchive", to: "staff#edit_unarchive"
        post "unarchive", to: "staff#update_unarchive"
      end
    end

    resources :application_forms_exports,
              path: "applications-export",
              only: :index

    resources :draft_application_forms,
              path: "applications/drafts",
              only: %i[index show destroy],
              param: :reference do
      member do
        get "delete"
        get "timeline"
        get "tasks/:task", to: "draft_application_forms#task", as: :task
        get "unlink_one_login",
            to: "draft_application_forms#edit_unlink_one_login"
        post "unlink_one_login",
             to: "draft_application_forms#update_unlink_one_login"
      end

      collection do
        post "filters/apply", to: "draft_application_forms#apply_filters"
        get "filters/clear", to: "draft_application_forms#clear_filters"
      end
    end

    resources :application_forms,
              path: "/applications",
              only: %i[index show destroy],
              param: :reference do
      collection do
        post "filters/apply", to: "application_forms#apply_filters"
        get "filters/clear", to: "application_forms#clear_filters"
        post "filters/sort", to: "application_forms#apply_sort"
      end

      member do
        get "email", to: "application_forms#edit_email"
        post "email", to: "application_forms#update_email"

        get "unlink_one_login", to: "application_forms#edit_unlink_one_login"
        post "unlink_one_login", to: "application_forms#update_unlink_one_login"

        get "name", to: "application_forms#edit_name"
        post "name", to: "application_forms#update_name"

        get "date-of-birth", to: "application_forms#edit_date_of_birth"
        post "date-of-birth", to: "application_forms#update_date_of_birth"

        get "status"
        get "timeline"
        get "withdraw"
      end

      get "assign-assessor", to: "assessor_assignments#new"
      post "assign-assessor", to: "assessor_assignments#create"
      get "assign-reviewer", to: "reviewer_assignments#new"
      post "assign-reviewer", to: "reviewer_assignments#create"

      resources :notes, only: %i[new create]

      resources :application_holds,
                path: "/application-holds",
                only: %i[new create edit update] do
        collection do
          post "new-submit", to: "application_holds#new_submit"
          get "new-confirm", to: "application_holds#new_confirm"
        end

        member do
          post "edit-submit", to: "application_holds#edit_submit"
          get "edit-confirm", to: "application_holds#edit_confirm"
          get "confirmation", to: "application_holds#confirmation"
        end
      end

      resources :work_histories, path: "/work-histories", only: %i[edit update]

      resources :qualifications, only: %i[edit update] do
        member do
          get "assign-teaching", to: "qualifications#edit_assign_teaching"
          post "assign-teaching", to: "qualifications#update_assign_teaching"

          get "invalid-country", to: "qualifications#invalid_country"
          get "invalid-work-duration",
              to: "qualifications#invalid_work_duration"
        end
      end

      resources :assessments, only: %i[edit update destroy] do
        member do
          get "review"
          get "rollback"

          get "edit-prioritisation", to: "assessments#edit_prioritisation"
          post "update-prioritisation", to: "assessments#update_prioritisation"

          get "confirm-prioritisation", to: "assessments#confirm_prioritisation"
        end

        resources :assessment_sections, path: "/sections", only: %i[show update]

        resource :assessment_recommendation_award,
                 controller: "assessment_recommendation_award",
                 path: "/recommendation/award",
                 only: %i[show edit update] do
          get "age-range-subjects",
              to: "assessment_recommendation_award#age_range_subjects"
          get "age-range-subjects/edit",
              to: "assessment_recommendation_award#edit_age_range_subjects"
          post "age-range-subjects/edit",
               to: "assessment_recommendation_award#update_age_range_subjects"
          get "confirm", to: "assessment_recommendation_award#edit_confirm"
          post "confirm", to: "assessment_recommendation_award#update_confirm"
        end

        resource :assessment_recommendation_decline,
                 controller: "assessment_recommendation_decline",
                 path: "/recommendation/decline",
                 only: %i[show edit update] do
          get "confirm", to: "assessment_recommendation_decline#edit_confirm"
          post "confirm", to: "assessment_recommendation_decline#update_confirm"
        end

        resource :assessment_recommendation_review,
                 controller: "assessment_recommendation_review",
                 path: "/recommendation/review",
                 only: %i[show edit update]

        resource :assessment_recommendation_verify,
                 controller: "assessment_recommendation_verify",
                 path: "/recommendation/verify",
                 only: %i[show edit update] do
          get "verify-qualifications",
              to: "assessment_recommendation_verify#edit_verify_qualifications"
          post "verify-qualifications",
               to:
                 "assessment_recommendation_verify#update_verify_qualifications"
          get "qualification-requests",
              to: "assessment_recommendation_verify#edit_qualification_requests"
          post "qualification-requests",
               to:
                 "assessment_recommendation_verify#update_qualification_requests"
          get "reference-requests",
              to: "assessment_recommendation_verify#edit_reference_requests"
          post "reference-requests",
               to: "assessment_recommendation_verify#update_reference_requests"
          get "professional-standing",
              to: "assessment_recommendation_verify#edit_professional_standing"
          post "professional-standing",
               to:
                 "assessment_recommendation_verify#update_professional_standing"
        end

        resources :consent_requests, path: "/consent-requests", only: %i[new] do
          collection do
            get "request", to: "consent_requests#edit_request"
            post "request", to: "consent_requests#update_request"
          end

          member do
            get "upload", to: "consent_requests#edit_upload"
            post "upload", to: "consent_requests#update_upload"
            get "check-upload", to: "consent_requests#check_upload"
            get "verify", to: "consent_requests#edit_verify"
            post "verify", to: "consent_requests#update_verify"
            get "verify-failed", to: "consent_requests#edit_verify_failed"
            post "verify-failed", to: "consent_requests#update_verify_failed"
            get "review", to: "consent_requests#edit_review"
            post "review", to: "consent_requests#update_review"
          end
        end

        resources :further_information_requests,
                  path: "/further-information-requests",
                  only: %i[new create edit update] do
          member do
            get "decline", to: "further_information_requests#edit_decline"
            post "decline", to: "further_information_requests#update_decline"

            get "follow-up", to: "further_information_requests#edit_follow_up"
            post "follow-up",
                 to: "further_information_requests#update_follow_up"

            get "confirm-follow-up",
                to: "further_information_requests#edit_confirm_follow_up"
            post "confirm-follow-up",
                 to: "further_information_requests#update_confirm_follow_up"
          end
        end

        resource :professional_standing_request,
                 path: "/professional-standing-request",
                 only: %i[show] do
          member do
            get "locate", to: "professional_standing_requests#edit_locate"
            post "locate", to: "professional_standing_requests#update_locate"
            get "request", to: "professional_standing_requests#edit_request"
            post "request", to: "professional_standing_requests#update_request"
            get "review", to: "professional_standing_requests#edit_review"
            post "review", to: "professional_standing_requests#update_review"
            get "verify", to: "professional_standing_requests#edit_verify"
            post "verify", to: "professional_standing_requests#update_verify"
            get "verify-failed",
                to: "professional_standing_requests#edit_verify_failed"
            post "verify-failed",
                 to: "professional_standing_requests#update_verify_failed"
          end
        end

        resources :prioritisation_work_history_checks,
                  path: "/prioritisation-work-history-checks",
                  only: %i[index edit update]

        resources :qualification_requests,
                  path: "/qualification-requests",
                  only: %i[index] do
          collection do
            get "consent-methods",
                to: "qualification_requests#index_consent_methods"
            get "check-consent-methods",
                to: "qualification_requests#check_consent_methods"

            get "unsigned-consent-document",
                to: "qualification_requests#edit_unsigned_consent_document"
            post "unsigned-consent-document",
                 to: "qualification_requests#update_unsigned_consent_document"
            get "generate-unsigned-consent-document",
                to: "qualification_requests#generate_unsigned_consent_document"
          end

          member do
            get "consent-method",
                to: "qualification_requests#edit_consent_method"
            post "consent-method",
                 to: "qualification_requests#update_consent_method"
            get "request", to: "qualification_requests#edit_request"
            post "request", to: "qualification_requests#update_request"
            get "verify", to: "qualification_requests#edit_verify"
            post "verify", to: "qualification_requests#update_verify"
            get "verify-failed", to: "qualification_requests#edit_verify_failed"
            post "verify-failed",
                 to: "qualification_requests#update_verify_failed"
            get "review", to: "qualification_requests#edit_review"
            post "review", to: "qualification_requests#update_review"
          end
        end

        resources :reference_requests,
                  path: "/reference-requests",
                  only: %i[index] do
          member do
            get "review", to: "reference_requests#edit_review"
            post "review", to: "reference_requests#update_review"
            get "verify", to: "reference_requests#edit_verify"
            post "verify", to: "reference_requests#update_verify"
            get "verify-failed", to: "reference_requests#edit_verify_failed"
            post "verify-failed", to: "reference_requests#update_verify_failed"

            get "resend-email", to: "reference_requests#edit_resend_email"
            post "resend-email", to: "reference_requests#update_resend_email"

            get "resend-email-confirmation",
                to: "reference_requests#resend_email_confirmation"
          end
        end

        resources :prioritisation_reference_requests,
                  path: "/prioritisation-reference-requests",
                  only: %i[index new create edit update] do
          collection do
            get "confirmation",
                to: "prioritisation_reference_requests#confirmation"
          end

          member do
            get "resend-email",
                to: "prioritisation_reference_requests#edit_resend_email"
            post "resend-email",
                 to: "prioritisation_reference_requests#update_resend_email"

            get "resend-email-confirmation",
                to:
                  "prioritisation_reference_requests#resend_email_confirmation"
          end
        end

        resources :decision_review_requests,
                  path: "/decision-review-requests",
                  only: %i[edit update] do
          get "confirm", to: "decision_review_requests#edit_confirm"
          post "confirm", to: "decision_review_requests#update_confirm"

          get "confirmation", to: "decision_review_requests#confirmation"
        end
      end
    end

    get "/application/documents/:document_id/uploads/:id",
        to: "uploads#show",
        as: :application_form_document_upload

    resources :eligibility_domains, path: "/eligibility-domains" do
      member do
        get "applications", to: "eligibility_domains#applications"

        get "archive", to: "eligibility_domains#edit_archive"
        post "archive", to: "eligibility_domains#update_archive"

        get "reactivate", to: "eligibility_domains#edit_reactivate"
        post "reactivate", to: "eligibility_domains#update_reactivate"
      end
    end

    resources :email_delivery_failures,
              path: "/email-delivery-failures",
              only: :index

    resources :suitability_records, path: "/suitability-records" do
      get "archive", on: :member
    end
  end

  namespace :eligibility_interface, path: "/eligibility" do
    root to: "start#root"

    resource :start, controller: "start", only: %i[show create]
    resource :result, controller: "result", only: %i[show]

    get "countries", to: "countries#new"
    post "countries", to: "countries#create"
    get "degree", to: "degrees#new"
    post "degree", to: "degrees#create"
    get "misconduct", to: "misconduct#new"
    post "misconduct", to: "misconduct#create"
    get "qualifications", to: "qualifications#new"
    post "qualifications", to: "qualifications#create"
    get "region", to: "region#new"
    post "region", to: "region#create"
    get "teach-children", to: "teach_children#new"
    post "teach-children", to: "teach_children#create"
    get "qualified-for-subject", to: "qualified_for_subject#new"
    post "qualified-for-subject", to: "qualified_for_subject#create"
    get "work-experience", to: "work_experience#new"
    post "work-experience", to: "work_experience#create"
    get "work-experience-referee", to: "work_experience_referee#new"
    post "work-experience-referee", to: "work_experience_referee#create"
    get "work-experience-in-england", to: "work_experience_in_england#new"
    post "work-experience-in-england", to: "work_experience_in_england#create"
  end

  namespace :support_interface, path: "/support" do
    root to: redirect("/support/features")

    mount FeatureFlags::Engine, at: "features"

    resources :countries, only: %i[index edit update new create] do
      get "preview", on: :member
    end

    resources :english_language_providers, only: %i[index edit update]

    resources :regions, only: %i[edit update] do
      get "preview", on: :member
    end

    devise_scope :staff do
      authenticate :staff do
        constraints(
          lambda do |request|
            request.env["warden"].user.support_console_permission? &&
              !request.env["warden"].user.archived?
          end,
        ) { mount MissionControl::Jobs::Engine, at: "/solid_queue_jobs" }
      end
    end
  end

  devise_for :staff,
             skip: %i[sessions invitations passwords confirmations unlocks],
             controllers: {
               omniauth_callbacks: "staff/omniauth_callbacks",
             }

  devise_scope :staff do
    get "/staff/sign_out",
        to: "staff/sessions#destroy",
        as: "destroy_staff_session"

    get "/staff/signed_out",
        to: "staff/sessions#signed_out",
        as: "staff_signed_out"

    get "/staff/invitation/new",
        to: "staff/invitations#new",
        as: "new_staff_invitation"
    post "/staff/invitation",
         to: "staff/invitations#create",
         as: "staff_invitation"
  end

  namespace :teacher_interface, path: "/teacher" do
    root to: redirect("/teacher/application")

    resource :application_form, path: "/application", except: %i[destroy] do
      get "/answers", to: "application_forms#answers"

      resource :personal_information,
               controller: :personal_information,
               only: %i[show] do
        member do
          get "name_and_date_of_birth",
              to: "personal_information#name_and_date_of_birth"
          post "name_and_date_of_birth",
               to: "personal_information#update_name_and_date_of_birth"
          get "alternative_name", to: "personal_information#alternative_name"
          post "alternative_name",
               to: "personal_information#update_alternative_name"
          get "check", to: "personal_information#check"
        end
      end

      resource :passport_document,
               controller: :passport_document,
               only: %i[show] do
        member do
          get "expiry_date", to: "passport_document#expiry_date"
          post "expiry_date", to: "passport_document#update_expiry_date"
          get "expired", to: "passport_document#expired"
          post "expired", to: "passport_document#update_expired"
          get "check", to: "passport_document#check"
        end
      end

      resources :qualifications, except: %i[show] do
        collection do
          get "check", to: "qualifications#check_collection"

          get "add-another", to: "qualifications#add_another"
          post "add-another", to: "qualifications#submit_add_another"

          get "part-of-degree", to: "qualifications#edit_part_of_degree"
          post "part-of-degree", to: "qualifications#update_part_of_degree"
        end

        member do
          get "delete"
          get "check", to: "qualifications#check_member"
        end
      end

      resource :english_language,
               controller: :english_language,
               path: "/english-language",
               only: %i[show] do
        member do
          constraints exemption_field: /citizenship|qualification/ do
            get "exemption/:exemption_field",
                to: "english_language#edit_exemption",
                as: "exemption"
            post "exemption/:exemption_field",
                 to: "english_language#update_exemption"
          end

          get "proof-method", to: "english_language#edit_proof_method"
          post "proof-method", to: "english_language#update_proof_method"

          get "provider", to: "english_language#edit_provider"
          post "provider", to: "english_language#update_provider"

          get "provider-reference",
              to: "english_language#edit_provider_reference"
          post "provider-reference",
               to: "english_language#update_provider_reference"

          get "check", to: "english_language#check"
        end
      end

      member do
        get "age_range", to: "age_range#edit"
        post "age_range", to: "age_range#update"

        get "subjects", to: "subjects#edit"
        post "subjects", to: "subjects#update"

        get "registration_number", to: "registration_number#edit"
        post "registration_number", to: "registration_number#update"
      end

      resources :work_histories, except: %i[show edit update] do
        collection do
          get "check", to: "work_histories#check_collection"

          get "add-another"
          post "add-another", to: "work_histories#submit_add_another"

          get "requirements_unmet", to: "work_histories#requirements_unmet"
        end

        member do
          get "school", to: "work_histories#edit_school"
          post "school", to: "work_histories#update_school"

          get "contact", to: "work_histories#edit_contact"
          post "contact", to: "work_histories#update_contact"

          get "check", to: "work_histories#check_member"
          get "delete"
        end
      end

      resources :other_england_work_histories, except: %i[show edit update] do
        collection do
          get "check", to: "other_england_work_histories#check_collection"

          get "meets-criteria",
              to: "other_england_work_histories#edit_meets_criteria"
          post "meets-criteria",
               to: "other_england_work_histories#update_meets_criteria"

          get "add-another"
          post "add-another",
               to: "other_england_work_histories#submit_add_another"
        end

        member do
          get "school", to: "other_england_work_histories#edit_school"
          post "school", to: "other_england_work_histories#update_school"

          get "contact", to: "other_england_work_histories#edit_contact"
          post "contact", to: "other_england_work_histories#update_contact"

          get "check", to: "other_england_work_histories#check_member"
          get "delete"
        end
      end

      resource :written_statement, only: %i[edit update]

      resources :documents, only: %i[show edit update] do
        resources :uploads, only: %i[show new create destroy] do
          get "delete", on: :member
        end
      end

      resources :further_information_requests, only: %i[show edit update] do
        resources :further_information_request_items,
                  path: "/items",
                  only: %i[edit update]
      end

      resources :consent_requests, path: "/consent-requests", only: %i[index] do
        member do
          get "download", to: "consent_requests#edit_download"
          post "download", to: "consent_requests#update_download"
        end

        collection do
          get "check"
          post "submit"
        end
      end

      resources :decision_review_requests,
                path: "/decision-review-requests",
                only: %i[index new create edit update] do
        collection do
          get "declaration", to: "decision_review_requests#edit_declaration"
          post "declaration", to: "decision_review_requests#update_declaration"
        end

        get "confirm", to: "decision_review_requests#edit_confirm"
        post "confirm", to: "decision_review_requests#update_confirm"

        get "confirmation", to: "decision_review_requests#confirmation"
      end
    end

    resources :reference_requests,
              path: "/references",
              param: :slug,
              only: %i[show edit update] do
      member do
        get "contact", to: "reference_requests#edit_contact"
        post "contact", to: "reference_requests#update_contact"

        get "dates", to: "reference_requests#edit_dates"
        post "dates", to: "reference_requests#update_dates"

        get "hours", to: "reference_requests#edit_hours"
        post "hours", to: "reference_requests#update_hours"

        get "children", to: "reference_requests#edit_children"
        post "children", to: "reference_requests#update_children"

        get "lessons", to: "reference_requests#edit_lessons"
        post "lessons", to: "reference_requests#update_lessons"

        get "reports", to: "reference_requests#edit_reports"
        post "reports", to: "reference_requests#update_reports"

        get "misconduct", to: "reference_requests#edit_misconduct"
        post "misconduct", to: "reference_requests#update_misconduct"

        get "satisfied", to: "reference_requests#edit_satisfied"
        post "satisfied", to: "reference_requests#update_satisfied"

        get "additional-information",
            to: "reference_requests#edit_additional_information"
        post "additional-information",
             to: "reference_requests#update_additional_information"
      end
    end

    resources :prioritisation_reference_requests,
              path: "/prioritisation-references",
              param: :slug,
              only: %i[show edit update] do
      member do
        get "contact", to: "prioritisation_reference_requests#edit_contact"
        post "contact", to: "prioritisation_reference_requests#update_contact"

        get "confirm-applicant",
            to: "prioritisation_reference_requests#edit_confirm_applicant"
        post "confirm-applicant",
             to: "prioritisation_reference_requests#update_confirm_applicant"
      end
    end
  end

  devise_for :teachers,
             path: "/teacher",
             controllers: {
               magic_links: "teachers/magic_links",
               registrations: "teachers/registrations",
               sessions: "teachers/sessions",
             }

  devise_scope :teacher do
    get "teacher/auth/gov_one/callback" => "teachers/omniauth_callbacks#gov_one"

    get "/teacher/sign_in_or_sign_up",
        to: "teachers/sessions#new_or_create",
        as: "create_or_new_teacher_session"
    post "/teacher/magic_link", to: "teachers/magic_links#create"

    get "/teacher/check_email",
        to: "teachers/sessions#check_email",
        as: "teacher_check_email"
    get "/teacher/signed_out",
        to: "teachers/sessions#signed_out",
        as: "teacher_signed_out"
  end

  resource :history, only: %i[] do
    get "back", to: "history#back", on: :collection
  end

  resources :personas, only: %i[index] do
    member do
      post "eligible", to: "personas#eligible_sign_in", as: "eligible_sign_in"
      post "staff", to: "personas#staff_sign_in", as: "staff_sign_in"
      post "teacher", to: "personas#teacher_sign_in", as: "teacher_sign_in"
    end

    collection do
      post "ineligible",
           to: "personas#ineligible_sign_in",
           as: "ineligible_sign_in"
    end
  end

  resources :autocomplete_locations, only: %i[index]
  resources :autocomplete_passport_country_of_issues, only: %i[index]

  resources :support_requests, path: "support-requests", only: %i[new create] do
    collection { get "confirmation", to: "support_requests#confirmation" }
  end

  resources :feedback_submissions, path: "feedback", only: %i[new create] do
    collection { get "confirmation", to: "feedback_submissions#confirmation" }
  end

  get "cookies", to: "static#cookies"
  get "email/:key", to: "static#email", as: "email"
  get "english-language-guidance", to: "static#english_language_guidance"

  root to: redirect("/eligibility")
end
