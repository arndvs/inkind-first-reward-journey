class SavedRestaurantsController < ApplicationController
  def destroy
    user = User.find(params[:user_id])
    saved = user.saved_restaurants.includes(:restaurant).find(params[:id])
    saved.destroy!
    redirect_to user_path(user), notice: "Removed #{saved.restaurant.name}."
  end

  def create
    user = User.find(params[:user_id])
    restaurant = Restaurant.find_by(id: params.expect(saved_restaurant: [ :restaurant_id ])[:restaurant_id])
    return render_user_page_with_errors(user, [ "Choose a restaurant." ]) if restaurant.nil?

    saved = user.saved_restaurants.build(restaurant: restaurant)
    if saved.save
      redirect_to user_path(user), notice: "Saved #{restaurant.name}."
    else
      render_user_page_with_errors(user, saved.errors.full_messages)
    end
  # A concurrent save of the same restaurant can pass validation and then lose the insert to the unique index.
  rescue ActiveRecord::RecordNotUnique
    render_user_page_with_errors(user, [ "#{restaurant.name} is already saved." ])
  end
end
