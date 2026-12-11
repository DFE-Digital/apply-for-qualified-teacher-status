# frozen_string_literal: true

require "rails_helper"

RSpec.describe UpdateTRSMatchJob do
  describe "#perform" do
    subject(:perform) { described_class.new.perform(application_form) }

    let(:application_form) do
      create(:application_form, :submitted, :with_personal_information)
    end

    before do
      allow(TRS::Client::V3::FindTeachers).to receive(:call).and_return([])
    end

    it "searches TRS for teachers" do
      expect(TRS::Client::V3::FindTeachers).to receive(:call).with(
        application_form:,
      )

      expect(TRS::Client::V3::FindTeachers).to receive(:call).with(
        application_form:,
        reverse_name: true,
      )

      perform
    end

    it "does not update the application form if no results are returned" do
      expect { perform }.to change(application_form, :trs_match).to(
        { "teachers" => [] },
      )
    end

    it "updates the application form with the TRN" do
      results = [
        {
          "date_of_birth" => application_form.date_of_birth.iso8601.to_s,
          "first_name" => "Jane",
          "last_name" => "Smith",
          "trn" => "1234567",
        },
        {
          "date_of_birth" => "1980-01-01",
          "first_name" => "Janet",
          "last_name" => "Jones",
          "trn" => "7654321",
        },
      ]

      allow(TRS::Client::V3::FindTeachers).to receive(:call).with(
        application_form:,
      ).and_return(results)

      expect { perform }.to change(application_form, :trs_match).to(
        { "teachers" => results },
      )
    end

    context "with previously recorded matches" do
      let(:existing_matches) { [{ "trn" => "1234567" }] }
      let(:reverse_results) { [] }

      before do
        application_form.update!(trs_match: { teachers: existing_matches })

        allow(TRS::Client::V3::FindTeachers).to receive(:call).with(
          application_form:,
          reverse_name: true,
        ).and_return(reverse_results)
      end

      it "clears matches when both searches successfully return no results" do
        expect { perform }.to change { application_form.reload.trs_match }.from(
          { "teachers" => existing_matches },
        ).to({ "teachers" => [] })
      end

      it "schedules the daily refresh after a successful search" do
        freeze_time do
          expect { perform }.to have_enqueued_job(described_class).with(
            application_form,
          ).at(24.hours.from_now)
        end
      end

      context "when the reversed-name search returns matches" do
        let(:reverse_results) { [{ "trn" => "7654321" }] }

        it "persists the reversed-name matches" do
          expect { perform }.to change { application_form.reload.trs_match }.to(
            { "teachers" => reverse_results },
          )
        end
      end

      context "when the initial search fails" do
        before do
          allow(TRS::Client::V3::FindTeachers).to receive(:call).with(
            application_form:,
          ).and_raise(TRS::Client::V3::FindTeachers::UnsuccessfulResponseError)
        end

        it "preserves matches without searching reversed names or refreshing daily" do
          expect(TRS::Client::V3::FindTeachers).not_to receive(:call).with(
            application_form:,
            reverse_name: true,
          )
          expect(described_class).not_to receive(:set)

          expect { perform }.to raise_error(
            TRS::Client::V3::FindTeachers::UnsuccessfulResponseError,
          )
          expect(application_form.reload.trs_match).to eq(
            { "teachers" => existing_matches },
          )
        end

        it "preserves matches and retries through the existing job handling" do
          expect {
            described_class.perform_now(application_form)
          }.to have_enqueued_job(described_class).with(application_form).at(
            be < 1.hour.from_now,
          )

          expect(application_form.reload.trs_match).to eq(
            { "teachers" => existing_matches },
          )
        end
      end

      context "when the reversed-name search fails" do
        before do
          allow(TRS::Client::V3::FindTeachers).to receive(:call).with(
            application_form:,
            reverse_name: true,
          ).and_raise(Faraday::ServerError)
        end

        it "preserves matches rather than replacing them with an empty result" do
          expect(described_class).not_to receive(:set)

          expect { perform }.to raise_error(Faraday::ServerError)
          expect(application_form.reload.trs_match).to eq(
            { "teachers" => existing_matches },
          )
        end
      end
    end

    context "when draft" do
      let(:application_form) { create(:application_form, :draft) }

      it "doesn't search TRS for teachers" do
        expect(TRS::Client::V3::FindTeachers).not_to receive(:call)

        perform
      end
    end

    context "when completed" do
      let(:application_form) { create(:application_form, :awarded) }

      it "doesn't search TRS for teachers" do
        expect(TRS::Client::V3::FindTeachers).not_to receive(:call)

        perform
      end
    end
  end
end
