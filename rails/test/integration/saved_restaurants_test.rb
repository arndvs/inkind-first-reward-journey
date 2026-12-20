require "test_helper"

class SavedRestaurantsTest < ActionDispatch::IntegrationTest
  # A save that passes validation but loses the insert to a concurrent save, as a double-submit can.
  class LosingSave < SavedRestaurant
    def save(*)
      raise ActiveRecord::RecordNotUnique, "duplicate key"
    end
  end

  test "a save that loses the race to a concurrent save shows a message, not a server error" do
    user = create_user("u_1001")
    restaurant = create_restaurant("r_101")

    SavedRestaurant.stub(:new, ->(*args, **options) { LosingSave.allocate.tap { |record| record.send(:initialize, *args, **options) } }) do
      post user_saved_restaurants_path(user), params: { saved_restaurant: { restaurant_id: restaurant.id } }
    end

    assert_response :unprocessable_content
    assert_includes response.body, "already saved"
  end
end
