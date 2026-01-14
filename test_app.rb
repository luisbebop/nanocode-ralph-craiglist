require 'minitest/autorun'
require 'rack/test'
require 'sqlite3'
require 'fileutils'
require 'uri'
require 'cgi'

# Load the Sinatra app
require_relative 'app'

class TestApp < Minitest::Test
  include Rack::Test::Methods

  def app
    Sinatra::Application
  end

  # Allow all hosts during testing
  def default_env
    { 'HTTP_HOST' => 'example.org',
      'HTTP_X_FORWARDED_HOST' => 'example.org',
      'rack.url_scheme' => 'http' }
  end

  def setup
    # Use a test database
    @test_db_path = 'test_ralph.db'
    @original_db_path = Object.const_get(:DB_PATH)
    
    # Copy constant but change file path
    Object.send(:remove_const, :DB_PATH) if defined?(DB_PATH)
    Object.const_set(:DB_PATH, @test_db_path)
    
    # Reinitialize database
    db = SQLite3::Database.new(@test_db_path)
    db.execute <<-SQL
      CREATE TABLE IF NOT EXISTS listings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        category TEXT NOT NULL,
        price TEXT,
        email TEXT NOT NULL,
        location TEXT,
        verified INTEGER DEFAULT 0,
        token TEXT NOT NULL,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    SQL
    
    # Reset the global $db variable
    $db = db
    
    # Insert test data
    setup_test_data
  end

  def teardown
    # Close database connection
    $db.close if $db
    # Remove test database file
    File.delete(@test_db_path) if File.exist?(@test_db_path)
    # Restore original DB_PATH
    Object.send(:remove_const, :DB_PATH)
    original_value = @original_db_path
    Object.const_set(:DB_PATH, original_value || 'ralph.db')
  end

  def setup_test_data
    # Insert verified listings
    @verified_listings = []
    @verified_tokens = {}
    [
      { title: 'Test Job', category: 'jobs', verified: 1, email: 'test@example.com', location: 'São Paulo, SP', price: 'R$ 5.000' },
      { title: 'Test Housing', category: 'housing', verified: 1, email: 'test2@example.com', location: 'Rio de Janeiro, RJ', price: 'R$ 2.000' },
      { title: 'Test Service', category: 'services', verified: 1, email: 'test3@example.com', location: 'Curitiba, PR' }
    ].each do |listing|
      token = SecureRandom.hex(16)
      $db.execute(
        'INSERT INTO listings (title, category, verified, email, location, price, token) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [listing[:title], listing[:category], listing[:verified], listing[:email], listing[:location], listing[:price], token]
      )
      id = $db.last_insert_row_id
      @verified_listings << id
      @verified_tokens[id] = token
    end

    # Insert unverified listing
    @unverified_token = SecureRandom.hex(16)
    $db.execute(
      'INSERT INTO listings (title, category, verified, email, location, token) VALUES (?, ?, ?, ?, ?, ?)',
      ['Unverified Item', 'for sale', 0, 'unverified@example.com', 'Manaus, AM', @unverified_token]
    )
    @unverified_id = $db.last_insert_row_id
  end

  # ========================================
  # Homepage Tests
  # ========================================
  
  def test_homepage_loads
    get '/'
    assert_equal 200, last_response.status
    assert_match(/Ralph/, last_response.body)
    assert_match(/Local classifieds/, last_response.body)
  end
  
  def test_homepage_shows_categories
    get '/'
    categories = ['community', 'housing', 'jobs', 'for sale', 'services', 'gigs']
    categories.each do |cat|
      assert_match(/<a href="\/category\/#{cat}">/, last_response.body)
    end
  end
  
  def test_homepage_shows_recent_listings
    get '/'
    assert_match(/Test Job/, last_response.body)
    assert_match(/Test Housing/, last_response.body)
    assert_match(/Test Service/, last_response.body)
    # Unverified listing should NOT appear
    refute_match(/Unverified Item/, last_response.body)
  end

  # ========================================
  # Category Tests
  # ========================================
  
  def test_category_page_loads
    get '/category/jobs'
    assert_equal 200, last_response.status
    assert_match(/Jobs/, last_response.body)
  end
  
  def test_category_shows_only_verified
    get '/category/jobs'
    assert_match(/Test Job/, last_response.body)
    refute_match(/Unverified Item/, last_response.body)
  end
  
  def test_category_filters_correctly
    get '/category/jobs'
    assert_match(/Test Job/, last_response.body)
    refute_match(/Test Housing/, last_response.body) # Different category
    
    get '/category/housing'
    assert_match(/Test Housing/, last_response.body)
    refute_match(/Test Job/, last_response.body)
  end
  
  def test_invalid_category_returns_404
    get '/category/nonexistent'
    assert_equal 404, last_response.status
  end

  # ========================================
  # Posting Tests
  # ========================================
  
  def test_post_form_loads
    get '/post'
    assert_equal 200, last_response.status
    assert_match(/Post a Listing/, last_response.body)
  end
  
  def test_create_listing
    initial_count = $db.execute('SELECT COUNT(*) FROM listings').first[0]
    
    post '/post', {
      title: 'New Test Item',
      category: 'jobs',
      email: 'new@example.com',
      location: 'Brasília, DF',
      price: 'R$ 3.000',
      description: 'Test description'
    }
    
    final_count = $db.execute('SELECT COUNT(*) FROM listings').first[0]
    assert_equal initial_count + 1, final_count
    
    # Check verification link is shown
    assert_match(/verification link/i, last_response.body)
    assert_match(/\/verify\//, last_response.body)
    
    # Check listing exists but is not verified
    listing = $db.execute('SELECT * FROM listings WHERE title = ?', 'New Test Item').first
    assert listing
    assert_equal 0, listing[7] # not verified
  end
  
  def test_create_listing_without_price
    post '/post', {
      title: 'Free Item',
      category: 'community',
      email: 'free@example.com',
      location: 'Salvador, BA'
    }
    
    assert_equal 200, last_response.status
    assert_match(/verification link/i, last_response.body)
    
    listing = $db.execute('SELECT * FROM listings WHERE title = ?', 'Free Item').first
    assert listing
    assert_nil listing[4] # price should be nil
  end
  
  def test_required_fields_validation_missing_title
    post '/post', {
      email: 'test@example.com',
      category: 'jobs'
    }
    
    assert_equal 200, last_response.status
    assert_match(/Title and email are required/, last_response.body)
  end
  
  def test_required_fields_validation_missing_email
    post '/post', {
      title: 'Test Item',
      category: 'jobs'
    }
    
    assert_equal 200, last_response.status
    assert_match(/Title and email are required/, last_response.body)
  end
  
  def test_required_fields_validation_empty_title
    post '/post', {
      title: '',
      email: 'test@example.com',
      category: 'jobs'
    }
    
    assert_equal 200, last_response.status
    assert_match(/Title and email are required/, last_response.body)
  end
  
  def test_invalid_category
    post '/post', {
      title: 'Test Item',
      email: 'test@example.com',
      category: 'invalid_category'
    }
    
    assert_equal 200, last_response.status
    assert_match(/Invalid category/, last_response.body)
  end

  # ========================================
  # Verification Tests
  # ========================================
  
  def test_verify_valid_token
    # Create an unverified listing
    token = SecureRandom.hex(16)
    $db.execute(
      'INSERT INTO listings (title, category, email, token, verified) VALUES (?, ?, ?, ?, 0)',
      ['Verify Test', 'community', 'verify@example.com', token]
    )
    
    get "/verify/#{token}"
    assert_equal 200, last_response.status
    assert_match(/verified successfully/i, last_response.body)
    
    # Check listing is now verified
    listing = $db.execute('SELECT verified FROM listings WHERE token = ?', token).first
    assert_equal 1, listing[0]
  end
  
  def test_verify_invalid_token
    get '/verify/invalidtoken123'
    assert_equal 404, last_response.status
    assert_match(/Invalid verification token/, last_response.body)
  end
  
  def test_verified_listing_appears
    # Get an unverified listing
    get '/category/community'
    initial_body = last_response.body

    # Verify it
    get "/verify/#{@unverified_token}"

    # Now check if it appears (URI encode the category name)
    get '/category/' + CGI.escape('for sale')
    assert_equal 200, last_response.status
    assert_match(/Unverified Item/, last_response.body)
  end
  
  def test_verify_already_verified_listing
    # Use our verified listing's token from the hash
    verified_id = @verified_listings.first
    token = @verified_tokens[verified_id]

    get "/verify/#{token}"
    assert_equal 200, last_response.status
    assert_match(/already been verified/i, last_response.body)
  end

  # ========================================
  # Listing Detail Tests
  # ========================================
  
  def test_listing_detail_loads
    verified_id = @verified_listings.first
    get "/listing/#{verified_id}"
    assert_equal 200, last_response.status
    assert_match(/Back to homepage/, last_response.body)
  end
  
  def test_unverified_listing_not_accessible
    get "/listing/#{@unverified_id}"
    assert_equal 404, last_response.status
    assert_match(/Listing not found/, last_response.body)
  end
  
  def test_nonexistent_listing_returns_404
    get '/listing/99999'
    assert_equal 404, last_response.status
  end

  # ========================================
  # Search Tests
  # ========================================
  
  def test_search_finds_matching
    get '/search', { q: 'São Paulo' }
    assert_equal 200, last_response.status
    assert_match(/Test Job/, last_response.body) # Located in São Paulo
  end
  
  def test_search_finds_by_title
    get '/search?q=Housing'
    assert_equal 200, last_response.status
    assert_match(/Test Housing/, last_response.body)
    refute_match(/Test Job/, last_response.body)
  end
  
  def test_search_only_verified
    get '/search?q=Unverified'
    assert_equal 200, last_response.status
    refute_match(/Unverified Item/, last_response.body)
  end
  
  def test_search_empty_query
    get '/search?q='
    assert_equal 200, last_response.status
    # Should show all verified listings
    assert_match(/Test Job/, last_response.body)
    assert_match(/Test Housing/, last_response.body)
    refute_match(/Unverified Item/, last_response.body)
  end
  
  def test_search_no_query_param
    get '/search'
    assert_equal 200, last_response.status
    # Should show all verified listings
    assert_match(/Test Job/, last_response.body)
  end
  
  def test_search_no_results
    get '/search?q=nonexistentxyz123'
    assert_equal 200, last_response.status
    assert_match(/No listings found/, last_response.body)
  end

  # ========================================
  # Delete Tests
  # ========================================
  
  def test_delete_with_valid_token
    # Create a listing to delete
    token = SecureRandom.hex(16)
    $db.execute(
      'INSERT INTO listings (title, category, email, token, verified) VALUES (?, ?, ?, ?, 1)',
      ['To Delete', 'community', 'delete@example.com', token]
    )
    id = $db.last_insert_row_id
    
    initial_count = $db.execute('SELECT COUNT(*) FROM listings').first[0]
    
    get "/delete/#{id}/#{token}"
    assert_equal 200, last_response.status
    assert_match(/Listing deleted successfully/i, last_response.body)
    
    final_count = $db.execute('SELECT COUNT(*) FROM listings').first[0]
    assert_equal initial_count - 1, final_count
  end
  
  def test_delete_invalid_token
    # Create a listing
    token = SecureRandom.hex(16)
    $db.execute(
      'INSERT INTO listings (title, category, email, token, verified) VALUES (?, ?, ?, ?, 1)',
      ['Protected', 'community', 'protected@example.com', token]
    )
    id = $db.last_insert_row_id
    
    # Try to delete with wrong token
    get "/delete/#{id}/wrongtoken"
    assert_equal 404, last_response.status
    assert_match(/Listing not found or invalid token/, last_response.body)
    
    # Listing should still exist
    listing = $db.execute('SELECT * FROM listings WHERE id = ?', id).first
    assert listing
  end
  
  def test_delete_nonexistent_listing
    get '/delete/99999/sometoken'
    assert_equal 404, last_response.status
  end
end