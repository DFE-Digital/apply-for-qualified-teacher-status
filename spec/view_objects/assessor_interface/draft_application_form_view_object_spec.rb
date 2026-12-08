# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssessorInterface::DraftApplicationFormViewObject do
  subject(:view_object) { described_class.new(application_form:) }

  let(:current_staff) { build(:staff) }

  let(:application_form) do
    build(
      :application_form,
      reference: "0000123",
      given_names: "",
      family_name: "",
      region: build(:region, country: build(:country, code: "FR")),
      teacher: build(:teacher, email: "example-draft@example.com"),
      created_at: Time.zone.local(2026, 5, 31, 12),
    )
  end

  around do |example|
    travel_to(Time.zone.local(2026, 11, 24, 12)) { example.run }
  end

  describe "#name" do
    it "returns Not provided when neither name has been entered" do
      expect(view_object.name).to eq("Not provided")
    end

    it "joins the given names and family name" do
      application_form.assign_attributes(
        given_names: "Example",
        family_name: "Applicant",
      )

      expect(view_object.name).to eq("Example Applicant")
    end

    it "returns only the given names when the family name is missing" do
      application_form.given_names = "Example"

      expect(view_object.name).to eq("Example")
    end

    it "returns only the family name when the given names are missing" do
      application_form.family_name = "Applicant"

      expect(view_object.name).to eq("Applicant")
    end
  end

  describe "#days_until_deletion" do
    it "counts down to six calendar months after creation" do
      expect(view_object.days_until_deletion).to eq("6 days")
    end

    it "uses the singular when one day remains" do
      application_form.created_at = Time.zone.local(2026, 5, 25, 12)

      expect(view_object.days_until_deletion).to eq("1 day")
    end

    it "returns zero days on the deletion date" do
      application_form.created_at = Time.zone.local(2026, 5, 24, 12)

      expect(view_object.days_until_deletion).to eq("0 days")
    end

    it "does not return negative days for an overdue draft" do
      application_form.created_at = Time.zone.local(2026, 5, 23, 12)

      expect(view_object.days_until_deletion).to eq("0 days")
    end
  end

  describe "#summary_rows" do
    it "presents draft details without editing actions" do
      expect(view_object.summary_rows(current_staff:)).to eq(
        [
          { key: { text: "Name" }, value: { text: "Not provided" } },
          { key: { text: "Country trained in" }, value: { text: "France" } },
          {
            key: {
              text: "Email",
            },
            value: {
              text: "example-draft@example.com",
            },
          },
          { key: { text: "GOV.UK One Login" }, value: { text: "Unlinked" } },
          { key: { text: "Draft created" }, value: { text: "31 May 2026" } },
          { key: { text: "Days until deletion" }, value: { text: "6 days" } },
          { key: { text: "Reference" }, value: { text: "0000123" } },
        ],
      )
    end

    it "shows the applicant's name when provided" do
      application_form.assign_attributes(
        given_names: "Example",
        family_name: "Applicant",
      )

      expect(view_object.summary_rows(current_staff:).first).to eq(
        key: {
          text: "Name",
        },
        value: {
          text: "Example Applicant",
        },
      )
    end

    it "shows a linked account without displaying the One Login identifier" do
      application_form.teacher.gov_one_id = "example-one-login-subject"

      expect(view_object.summary_rows(current_staff:)[3]).to eq(
        key: {
          text: "GOV.UK One Login",
        },
        value: {
          text: "Linked",
        },
      )
    end

    %i[assess_permission verify_permission].each do |permission|
      it "adds a One Login Change link for linked accounts with #{permission}" do
        current_staff.public_send("#{permission}=", true)
        application_form.teacher.gov_one_id = "example-one-login-subject"

        expect(view_object.summary_rows(current_staff:)[3]).to eq(
          key: {
            text: "GOV.UK One Login",
          },
          value: {
            text: "Linked",
          },
          actions: [
            {
              visually_hidden_text: "GOV.UK One Login",
              href: "/assessor/applications/drafts/0000123/unlink_one_login",
            },
          ],
        )
      end
    end

    it "does not add a Change link to an unlinked account even with permission" do
      current_staff.assess_permission = true

      expect(view_object.summary_rows(current_staff:)[3]).to eq(
        key: {
          text: "GOV.UK One Login",
        },
        value: {
          text: "Unlinked",
        },
      )
    end
  end

  describe "#task_list_sections" do
    before do
      application_form.assign_attributes(
        needs_work_history: true,
        needs_written_statement: true,
        needs_registration_number: true,
        includes_prioritisation_features: true,
        requires_passport_as_identity_proof: false,
        teaching_authority_provides_written_statement: false,
        personal_information_status: "in_progress",
        identification_document_status: "error",
        age_range_status: "completed",
        subjects_status: "update_needed",
        work_history_status: "completed",
      )
    end

    it "returns exact task sections with draft links only for started tasks" do
      expect(view_object.task_list_sections).to eq(
        [
          {
            title: "About you",
            items: [
              {
                key: :personal_information,
                name: "Enter your personal information",
                status: "in_progress",
                link:
                  "/assessor/applications/drafts/0000123/tasks/personal_information",
              },
              {
                key: :identification_document,
                name: "Upload your identity document",
                status: "error",
                link:
                  "/assessor/applications/drafts/0000123/tasks/identification_document",
              },
            ],
          },
          {
            title: "Your qualifications",
            items: [
              {
                key: :qualifications,
                name: "Add your teaching qualifications",
                status: "not_started",
                link: nil,
              },
              {
                key: :age_range,
                name: "Enter the age range you can teach",
                status: "completed",
                link: "/assessor/applications/drafts/0000123/tasks/age_range",
              },
              {
                key: :subjects,
                name: "Enter the subjects you can teach",
                status: "update_needed",
                link: "/assessor/applications/drafts/0000123/tasks/subjects",
              },
            ],
          },
          {
            title: "Your English language proficiency",
            items: [
              {
                key: :english_language,
                name: "Verify your English language proficiency",
                status: "not_started",
                link: nil,
              },
            ],
          },
          {
            title: "Your work history",
            items: [
              {
                key: :work_history,
                name: "Add your work history",
                status: "completed",
                link:
                  "/assessor/applications/drafts/0000123/tasks/work_history",
              },
              {
                key: :other_england_work_history,
                name: "Add other work experience in England",
                status: "not_started",
                link: nil,
              },
            ],
          },
          {
            title: "Proof that you’re recognised as a teacher",
            items: [
              {
                key: :registration_number,
                name: "Enter your teacher reference number",
                status: "not_started",
                link: nil,
              },
              {
                key: :written_statement,
                name: "Upload your written statement",
                status: "not_started",
                link: nil,
              },
            ],
          },
        ],
      )
    end
  end

  describe "#find_task!" do
    %w[in_progress completed error update_needed].each do |status|
      it "returns the exact task when its status is #{status}" do
        application_form.personal_information_status = status

        expect(view_object.find_task!("personal_information")).to eq(
          key: :personal_information,
          name: "Enter your personal information",
          status:,
          link:
            "/assessor/applications/drafts/0000123/tasks/personal_information",
        )
      end
    end

    it "raises RecordNotFound for a task that has not been started" do
      expect { view_object.find_task!("personal_information") }.to raise_error(
        ActiveRecord::RecordNotFound,
      )
    end

    it "raises RecordNotFound for an unknown task" do
      expect { view_object.find_task!("unknown") }.to raise_error(
        ActiveRecord::RecordNotFound,
      )
    end
  end

  describe "#task_summary_partial" do
    it "returns the qualifications summary for the qualifications task" do
      expect(view_object.task_summary_partial(key: :qualifications)).to eq(
        "shared/application_form/qualifications_summary",
      )
    end

    it "returns the work history summary for teaching work history" do
      expect(view_object.task_summary_partial(key: :work_history)).to eq(
        "shared/application_form/work_history_summary",
      )
    end

    it "reuses the work history summary for other England work history" do
      expect(
        view_object.task_summary_partial(key: :other_england_work_history),
      ).to eq("shared/application_form/work_history_summary")
    end
  end
end
