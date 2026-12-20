class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Two processes can both miss the row and both insert it. The one that loses the insert finds the row the other made.
  def self.find_or_create_by_safely!(attributes, &block)
    find_or_create_by!(attributes, &block)
  rescue ActiveRecord::RecordNotUnique
    find_by!(attributes)
  end
end
