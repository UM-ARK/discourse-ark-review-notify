# frozen_string_literal: true

module Jobs
  class ArkReviewNotify < ::Jobs::Base
    def execute(args)
      DiscourseArkReviewNotify::Notifier.notify!(args[:reviewable_id])
    end
  end
end
