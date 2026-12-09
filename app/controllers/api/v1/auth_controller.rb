class Api::V1::AuthController < ApplicationController
    
  def login
    user = User.find_by(username: login_params[:username])
      if user && user.authenticate(login_params[:password])
        token = JWT.encode({user_id: user.id}, secret, 'HS256')
        render json: {user: user.as_json(except: [:password_digest]), token: token}
      else
        render json: {errors: user.errors.full_messages}
      end
  end

  def persist
    user = current_user
    return render_unauthorized_response unless user

    render json: user.as_json(except: [:password_digest])
  end

  private

  def login_params
    params.require(:auth).permit(:username, :password)
  end

end
