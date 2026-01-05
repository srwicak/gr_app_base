# frozen_string_literal: true

class HomeController < ApplicationController
  # Skip authentication for public landing page
  skip_before_action :authenticate_user!, only: [:index]

  def index
    if user_signed_in?
      redirect_to dashboard_path
    else
      # Public landing page
      @total_provinces = Region.where(region_type: :province).count
      @total_regencies = Region.where(region_type: :regency).count
      @total_districts = Region.where(region_type: :district).count
    end
  end

  def stress_cpu
    duration = (params[:duration] || 10).to_i
    end_time = Time.current + duration.seconds

    # Target: 80% CPU usage
    # Cycle: 100ms (80ms work, 20ms sleep)

    while Time.current < end_time
      batch_start = Time.current

      # Busy loop for ~80ms
      Math.sqrt(rand) while (Time.current - batch_start) < 0.08

      # Sleep for ~20ms
      sleep(0.02)
    end

    render plain: "Finished CPU stress test (80% load) for #{duration} seconds"
  end
end
