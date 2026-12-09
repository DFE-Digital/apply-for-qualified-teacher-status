# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeacherInterface::ApplicationFormTaskListViewObject do
  subject(:sections) { described_class.new(application_form:).sections }

  let(:application_form) do
    build(
      :application_form,
      created_at: Time.zone.local(2026, 1, 1),
      needs_work_history: false,
      needs_written_statement: false,
      needs_registration_number: false,
      requires_passport_as_identity_proof: false,
      includes_prioritisation_features: false,
      teaching_authority_provides_written_statement: false,
      personal_information_status: "in_progress",
      identification_document_status: "error",
      qualifications_status: "completed",
      age_range_status: "update_needed",
      subjects_status: "not_started",
      english_language_status: "completed",
    )
  end

  let(:about_you_section) do
    {
      title: "About you",
      items: [
        {
          key: :personal_information,
          name: "Enter your personal information",
          status: "in_progress",
        },
        {
          key: :identification_document,
          name: "Upload your identity document",
          status: "error",
        },
      ],
    }
  end

  let(:qualifications_section) do
    {
      title: "Your qualifications",
      items: [
        {
          key: :qualifications,
          name: "Add your teaching qualifications",
          status: "completed",
        },
        {
          key: :age_range,
          name: "Enter the age range you can teach",
          status: "update_needed",
        },
        {
          key: :subjects,
          name: "Enter the subjects you can teach",
          status: "not_started",
        },
      ],
    }
  end

  let(:english_language_section) do
    {
      title: "Your English language proficiency",
      items: [
        {
          key: :english_language,
          name: "Verify your English language proficiency",
          status: "completed",
        },
      ],
    }
  end

  describe "#sections" do
    it "returns exactly the required sections and stored task statuses in order" do
      expect(sections).to eq(
        [about_you_section, qualifications_section, english_language_section],
      )
    end

    context "when a passport is required as identity proof" do
      before do
        application_form.assign_attributes(
          requires_passport_as_identity_proof: true,
          passport_document_status: "in_progress",
        )
      end

      it "replaces the identity document task with the passport task" do
        expect(sections).to eq(
          [
            {
              title: "About you",
              items: [
                {
                  key: :personal_information,
                  name: "Enter your personal information",
                  status: "in_progress",
                },
                {
                  key: :passport_document,
                  name: "Upload your passport",
                  status: "in_progress",
                },
              ],
            },
            qualifications_section,
            english_language_section,
          ],
        )
      end
    end

    context "when the application was created before the new regulations" do
      before do
        application_form.created_at = Time.zone.local(2023, 1, 31, 23, 59, 59)
      end

      it "omits the English language section" do
        expect(sections).to eq([about_you_section, qualifications_section])
      end
    end

    context "when the application was created at the start of the new regulations" do
      before { application_form.created_at = Time.zone.local(2023, 2, 1) }

      it "includes the English language section" do
        expect(sections).to eq(
          [about_you_section, qualifications_section, english_language_section],
        )
      end
    end

    context "when work history is required" do
      before do
        application_form.assign_attributes(
          needs_work_history: true,
          work_history_status: "in_progress",
        )
      end

      let(:work_history_section) do
        {
          title: "Your work history",
          items: [
            {
              key: :work_history,
              name: "Add your work history",
              status: "in_progress",
            },
          ],
        }
      end

      it "adds the work history section" do
        expect(sections).to eq(
          [
            about_you_section,
            qualifications_section,
            english_language_section,
            work_history_section,
          ],
        )
      end

      context "when work history is completed without prioritisation features" do
        before { application_form.work_history_status = "completed" }

        it "does not add other England work history" do
          expect(sections).to eq(
            [
              about_you_section,
              qualifications_section,
              english_language_section,
              {
                title: "Your work history",
                items: [
                  {
                    key: :work_history,
                    name: "Add your work history",
                    status: "completed",
                  },
                ],
              },
            ],
          )
        end
      end

      context "when the application includes prioritisation features" do
        before { application_form.includes_prioritisation_features = true }

        it "does not add other England work history before teaching work history is completed" do
          expect(sections).to eq(
            [
              about_you_section,
              qualifications_section,
              english_language_section,
              work_history_section,
            ],
          )
        end

        context "when teaching work history is completed" do
          before do
            application_form.assign_attributes(
              work_history_status: "completed",
              other_england_work_history_status: "in_progress",
            )
          end

          it "adds other England work history after teaching work history" do
            expect(sections).to eq(
              [
                about_you_section,
                qualifications_section,
                english_language_section,
                {
                  title: "Your work history",
                  items: [
                    {
                      key: :work_history,
                      name: "Add your work history",
                      status: "completed",
                    },
                    {
                      key: :other_england_work_history,
                      name: "Add other work experience in England",
                      status: "in_progress",
                    },
                  ],
                },
              ],
            )
          end
        end
      end
    end

    context "when only a registration number is required" do
      before do
        application_form.assign_attributes(
          needs_registration_number: true,
          registration_number_status: "completed",
        )
      end

      it "adds a recognition section containing only the registration number task" do
        expect(sections).to eq(
          [
            about_you_section,
            qualifications_section,
            english_language_section,
            {
              title: "Proof that you’re recognised as a teacher",
              items: [
                {
                  key: :registration_number,
                  name: "Enter your teacher reference number",
                  status: "completed",
                },
              ],
            },
          ],
        )
      end
    end

    context "when only a written statement is required" do
      before do
        application_form.assign_attributes(
          needs_written_statement: true,
          written_statement_status: "error",
        )
      end

      it "adds a recognition section containing only the statement upload task" do
        expect(sections).to eq(
          [
            about_you_section,
            qualifications_section,
            english_language_section,
            {
              title: "Proof that you’re recognised as a teacher",
              items: [
                {
                  key: :written_statement,
                  name: "Upload your written statement",
                  status: "error",
                },
              ],
            },
          ],
        )
      end

      context "when the teaching authority provides the statement" do
        before do
          application_form.teaching_authority_provides_written_statement = true
        end

        it "uses the provide wording instead of upload" do
          expect(sections).to eq(
            [
              about_you_section,
              qualifications_section,
              english_language_section,
              {
                title: "Proof that you’re recognised as a teacher",
                items: [
                  {
                    key: :written_statement,
                    name: "Provide your written statement",
                    status: "error",
                  },
                ],
              },
            ],
          )
        end
      end
    end

    context "when both recognition tasks are required" do
      before do
        application_form.assign_attributes(
          needs_registration_number: true,
          needs_written_statement: true,
          registration_number_status: "in_progress",
          written_statement_status: "update_needed",
        )
      end

      it "places the registration number before the written statement" do
        expect(sections).to eq(
          [
            about_you_section,
            qualifications_section,
            english_language_section,
            {
              title: "Proof that you’re recognised as a teacher",
              items: [
                {
                  key: :registration_number,
                  name: "Enter your teacher reference number",
                  status: "in_progress",
                },
                {
                  key: :written_statement,
                  name: "Upload your written statement",
                  status: "update_needed",
                },
              ],
            },
          ],
        )
      end
    end
  end
end
