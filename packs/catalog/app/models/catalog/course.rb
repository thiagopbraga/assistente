module Catalog
  class Course < ApplicationRecord
    has_many :lessons, -> { ordered }, dependent: :destroy

    validates :title, presence: true, uniqueness: true
  end
end
