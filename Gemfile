source 'https://rubygems.org'

ruby '3.4.7'

# Rails 8.0
gem 'rails', '~> 8.0.0'

# Web Server
gem 'puma', '>= 5.0' # Use the Puma web server

# Asset pipeline
gem 'importmap-rails'   # Use JavaScript with ESM import maps
gem 'propshaft'         # The modern asset pipeline for Rails
gem 'stimulus-rails'    # Hotwire's modest JavaScript framework
gem 'turbo-rails'       # Hotwire's SPA-like page accelerator

# Database & Background Jobs (Rails 8 Native)
gem 'pg', '~> 1.5'                    # PostgreSQL adapter
gem 'solid_cable', '~> 1.0'           # Database-backed Action Cable backend
gem 'solid_cache', '~> 1.0'           # Database-backed Active Support::Cache
gem 'solid_queue', '~> 1.0'           # Database-backed Active Job backend (Rails 8)

# Authentication & Authorization
gem 'devise', '~> 4.9'                # Authentication solution
gem 'pundit', '~> 2.3'                # Simple authorization library

# File uploads
gem 'image_processing', '~> 1.14'

# Document & Export Processing
gem 'prawn', '~> 2.5'                   # PDF generation
gem 'prawn-table', '~> 0.2.2'           # PDF table support      # Use Active Storage variants
gem 'rubyzip', '~> 2.3'                 # ZIP archive creation

# Hierarchy & Tree structures
gem 'ancestry', '~> 4.3' # Organize records into tree structures

# Forms & UI
gem 'simple_form', '~> 5.3'           # Forms made easy
gem 'tailwindcss-rails', '~> 3.0'     # Tailwind CSS framework

# JSON serialization
gem 'jbuilder' # Build JSON APIs with ease

# Pagination
gem 'kaminari', '~> 1.2'

# Use Redis for Action Cable and caching
gem 'redis', '>= 4.0.1'

# Windows timezone data
gem 'tzinfo-data', platforms: %i[windows jruby]

# Performance & Monitoring
gem 'bootsnap', require: false        # Reduces boot times through caching
gem 'thruster', require: false        # HTTP/2 proxy for production

# Security
gem 'bcrypt', '~> 3.1.7' # Use Active Model has_secure_password

# Deployment
gem 'kamal', require: false # Deploy with containers (optional)

# Use Kredis to get higher-level data types in Redis
# gem "kredis"

group :development, :test do
  # Debugging
  gem 'brakeman', require: false # Security vulnerability scanner
  gem 'debug', platforms: %i[mri windows], require: false
  gem 'rubocop-rails-omakase', require: false # Rails code style checking

  # Testing
  gem 'factory_bot_rails', '~> 6.4'
  gem 'faker', '~> 3.2'
  gem 'rspec-rails', '~> 7.0'
end

group :development do
  # Web console & debugging
  gem 'error_highlight', '>= 0.4.0', platforms: [:ruby]
  gem 'web-console'

  # Performance
  gem 'rack-mini-profiler'

  # Better errors
  gem 'better_errors'
  gem 'binding_of_caller'
end

group :test do
  # Testing utilities
  gem 'capybara'
  gem 'database_cleaner-active_record'
  gem 'selenium-webdriver'
  gem 'shoulda-matchers', '~> 6.0'
  gem 'simplecov', require: false # Code coverage
end
