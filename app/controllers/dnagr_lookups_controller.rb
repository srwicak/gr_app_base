# frozen_string_literal: true

# Controller for DNAGR (Daftar Nomor Anggota Gerakan Rakyat) lookups
# Used for AJAX requests from member registration form

class DnagrLookupsController < ApplicationController
  before_action :authenticate_user!

  # GET /dnagr_lookups/:dnagr_number
  # or
  # GET /dnagr_lookups/lookup?dnagr_number=GR123456
  def show
    dnagr_number = params[:id] || params[:dnagr_number]

    result = DnagrService.lookup(dnagr_number)

    if result[:success]
      render json: {
        success: true,
        data: result[:data]
      }
    else
      render json: {
        success: false,
        error: result[:error]
      }, status: :not_found
    end
  end

  # POST /dnagr_lookups/validate
  # Validate if DNAGR number exists
  def validate
    dnagr_number = params[:dnagr_number]

    result = DnagrService.validate(dnagr_number)

    render json: {
      valid: result[:valid],
      error: result[:error]
    }
  end

  # POST /dnagr_lookups/batch
  # Lookup multiple DNAGR numbers at once
  def batch
    dnagr_numbers = params[:dnagr_numbers] || []

    results = dnagr_numbers.map do |number|
      result = DnagrService.lookup(number)
      {
        dnagr_number: number,
        success: result[:success],
        data: result[:data],
        error: result[:error]
      }
    end

    render json: {
      success: true,
      results: results
    }
  end
end
