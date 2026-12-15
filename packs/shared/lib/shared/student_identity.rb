require "securerandom"

module Shared
  # Identifica o aluno sem login: um UUID anônimo num cookie assinado.
  #
  # Nos controllers dos módulos:
  #   include Shared::StudentIdentity
  #   ... current_student_id ...
  module StudentIdentity
    extend ActiveSupport::Concern

    COOKIE_NAME = :student_id

    private
      def current_student_id
        @current_student_id ||= cookies.signed[COOKIE_NAME].presence || create_student_id
      end

      def create_student_id
        SecureRandom.uuid.tap do |uuid|
          cookies.signed.permanent[COOKIE_NAME] = { value: uuid, httponly: true, same_site: :lax }
        end
      end
  end
end
