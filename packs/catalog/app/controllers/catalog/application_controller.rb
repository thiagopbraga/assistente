module Catalog
  class ApplicationController < ActionController::Base
    include Shared::StudentIdentity

    # Usa o layout do app (a "casca" da página: menu, rodapé).
    layout "application"
  end
end
