# frozen_string_literal: true

# Service to lookup member data from DNAGR (Daftar Nomor Anggota Gerakan Rakyat)
# Usage:
#   result = DnagrService.lookup('GR123456')
#   if result[:success]
#     data = result[:data]
#     # data[:full_name], data[:nik], data[:phone]
#   end

class DnagrService
  BASE_URL = ENV.fetch('DNAGR_API_URL', 'https://api.dnagr.example.com')
  API_KEY = ENV.fetch('DNAGR_API_KEY', nil)

  class << self
    def lookup(dnagr_number)
      new.lookup(dnagr_number)
    end

    def validate(dnagr_number)
      new.validate(dnagr_number)
    end
  end

  def initialize
    @errors = []
  end

  # Lookup member data by DNAGR number
  def lookup(dnagr_number)
    return invalid_response('Nomor DNAGR tidak boleh kosong') if dnagr_number.blank?

    # In production, this would make an actual API call
    # For now, use mock data for development
    if Rails.env.development? || Rails.env.test? || API_KEY.nil?
      mock_lookup(dnagr_number)
    else
      api_lookup(dnagr_number)
    end
  end

  # Validate if DNAGR number is valid (exists in system)
  def validate(dnagr_number)
    return { valid: false, error: 'Nomor DNAGR tidak boleh kosong' } if dnagr_number.blank?

    result = lookup(dnagr_number)
    { valid: result[:success], error: result[:error] }
  end

  private

  def mock_lookup(dnagr_number)
    # Simulate API response delay
    # sleep(0.5) # Uncomment for realistic latency simulation

    # Generate realistic mock data based on DNAGR number
    # DNAGR format: GR-XXXXXX (example)
    clean_number = dnagr_number.to_s.gsub(/[^0-9A-Za-z]/, '')

    # Return error for specific test cases
    return invalid_response('Nomor DNAGR tidak ditemukan') if clean_number == 'INVALID'
    return invalid_response('Nomor DNAGR sudah tidak aktif') if clean_number == 'EXPIRED'

    # Generate mock data
    # Use the number to seed randomness for consistent results
    seed = clean_number.bytes.sum
    rng = Random.new(seed)

    # Gender: determine from last digit (odd = male, even = female)
    is_female = clean_number.last.to_i.even?

    # Generate NIK (16 digits)
    province_code = %w[31 32 33 34 35 36 51 52 53 61 62 63 64 71 72 73 74 11 12 13 14 15 16 17 18].sample(random: rng)
    regency_code = format('%02d', rng.rand(1..20))
    district_code = format('%02d', rng.rand(1..15))

    # Birth date encoded in NIK
    birth_day = rng.rand(1..28)
    birth_day += 40 if is_female # Female adds 40 to day in Indonesian NIK
    birth_month = rng.rand(1..12)
    birth_year_short = rng.rand(60..95) # 1960-1995

    sequence = format('%04d', rng.rand(1..9999))
    nik = "#{province_code}#{regency_code}#{district_code}#{format('%02d',
                                                                   birth_day)}#{format('%02d',
                                                                                       birth_month)}#{format('%02d',
                                                                                                             birth_year_short)}#{sequence}"

    # Generate name
    first_names_male = %w[Ahmad Muhammad Budi Joko Agus Dedi Andi Hendra Eko Arif]
    first_names_female = %w[Siti Dewi Ani Rina Sri Yuni Wati Ningsih Lestari Ratna]
    last_names = %w[Santoso Wijaya Susanto Pratama Hidayat Kurniawan Saputra Putra Wibowo Nugroho]

    first_name = is_female ? first_names_female.sample(random: rng) : first_names_male.sample(random: rng)
    last_name = last_names.sample(random: rng)
    full_name = "#{first_name} #{last_name}"

    # Generate phone number
    phone_prefix = %w[0812 0813 0821 0822 0852 0853 0857 0858].sample(random: rng)
    phone_suffix = format('%08d', rng.rand(10_000_000..99_999_999))
    phone = "#{phone_prefix}#{phone_suffix}"

    {
      success: true,
      data: {
        dnagr_number: dnagr_number,
        full_name: full_name,
        nik: nik,
        phone: phone,
        gender: is_female ? 'female' : 'male',
        status: 'active',
        registered_at: (Date.current - rng.rand(30..1000).days).to_s
      }
    }
  end

  def api_lookup(dnagr_number)
    # Real API call implementation

    conn = Faraday.new(url: BASE_URL) do |f|
      f.request :json
      f.response :json
      f.adapter Faraday.default_adapter
      f.options.timeout = 10
      f.options.open_timeout = 5
    end

    response = conn.get("/api/v1/members/#{dnagr_number}") do |req|
      req.headers['Authorization'] = "Bearer #{API_KEY}"
      req.headers['Accept'] = 'application/json'
    end

    if response.success?
      data = response.body
      {
        success: true,
        data: {
          dnagr_number: dnagr_number,
          full_name: data['full_name'] || data['name'],
          nik: data['nik'],
          phone: data['phone'] || data['phone_number'],
          gender: data['gender'],
          status: data['status'] || 'active',
          registered_at: data['registered_at'] || data['created_at']
        }
      }
    else
      case response.status
      when 404
        invalid_response('Nomor DNAGR tidak ditemukan')
      when 401, 403
        invalid_response('Akses API DNAGR tidak diizinkan')
      else
        invalid_response("Error dari API DNAGR: #{response.status}")
      end
    end
  rescue Faraday::TimeoutError
    invalid_response('Koneksi ke API DNAGR timeout')
  rescue Faraday::ConnectionFailed
    invalid_response('Tidak dapat terhubung ke API DNAGR')
  rescue StandardError => e
    Rails.logger.error("DNAGR API Error: #{e.message}")
    invalid_response('Terjadi kesalahan saat mengakses API DNAGR')
  end

  def invalid_response(error_message)
    {
      success: false,
      error: error_message,
      data: nil
    }
  end
end
