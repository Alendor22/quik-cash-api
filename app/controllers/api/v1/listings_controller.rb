class Api::V1::ListingsController < ApplicationController
  before_action :set_listing, only: [:show, :update, :destroy]
  before_action :render_unauthorized_response, only: [:create, :update, :destroy]

  # GET /listings
  def index
    listings = Listing.all

    render json: listings
  end

  # GET /listings/1
  def show
    render json: @listing
  end

  # POST /listings
  def create
    return render_unauthorized_response unless current_user

    listing = Listing.new(listing_params.merge(seller_id: current_user.id))
      if listing.save
        render json: listing, status: :created
      else
        render json: listing.errors, status: :unprocessable_entity
      end
  end

  # PATCH/PUT /listings/1
  def update
    if @listing.seller_id == current_user&.id
      update_attributes = listing_params.except(:seller_id, :buyer_id)
      update_attributes[:buyer_id] = current_user.id if listing_params[:sold] && current_user
    elsif !@listing.sold? && listing_params[:sold] && current_user
      update_attributes = { sold: true, buyer_id: current_user.id }
    else
      return render json: { error: "You cannot modify this listing." }, status: :forbidden
    end

    if @listing.update(update_attributes)
      render json: @listing
    else
      render json: @listing.errors, status: :unprocessable_entity
    end
  end

  # DELETE /listings/1
  def destroy
    return render json: { error: "You cannot delete this listing." }, status: :forbidden unless @listing.seller_id == current_user&.id

    @listing.destroy
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_listing
      @listing = Listing.find(params[:id])
    end

    # Only allow a trusted parameter "white list" through.
    def listing_params
      params.require(:listing).permit(:item_name, :description, :price, :seller_id, :sold, :buyer_id)
    end
end
