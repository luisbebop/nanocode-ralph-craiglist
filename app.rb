require 'sinatra'
require 'sinatra/base'
require 'sqlite3'
require 'securerandom'
require 'date'

# Disable Rack::Protection middleware completely before Sinatra loads
require 'rack/protection'
module Rack
  module Protection
    class HostAuthorization
      def initialize(app, *)
        @app = app
      end

      def call(env)
        @app.call(env)  # Always pass through
      end
    end
  end
end

# Configure Sinatra at class level
configure do
  disable :protection
  set :protection, false
end

# Database setup
DB_PATH = File.expand_path('ralph.db', __dir__)

def init_db
  db = SQLite3::Database.new(DB_PATH)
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
  db
end

$db = init_db

CATEGORIES = ['community', 'housing', 'jobs', 'for sale', 'services', 'gigs']

helpers do
  def time_ago(timestamp)
    return "unknown" if timestamp.nil? || timestamp.to_s.empty?
    seconds = Time.now - Time.parse(timestamp)
    minutes = (seconds / 60).to_i
    hours = (seconds / 3600).to_i
    days = (seconds / 86400).to_i
    
    if days > 0
      "#{days}d ago"
    elsif hours > 0
      "#{hours}h ago"
    elsif minutes > 0
      "#{minutes}m ago"
    else
      "just now"
    end
  rescue ArgumentError, TypeError
    "unknown"
  end
end

# Homepage - categories + recent listings
get '/' do
  @categories = CATEGORIES
  @recent_listings = $db.execute('SELECT * FROM listings WHERE verified = 1 ORDER BY created_at DESC LIMIT 10')
  erb :home
end

# Category page
# Category page
get '/category/:name' do
  # Decode URL-encoded category name (e.g., "for+sale" or "for%20sale" -> "for sale")
  require 'uri'
  @category = URI.decode_www_form_component(params[:name])

  halt 404 unless CATEGORIES.include?(@category)

  @listings = $db.execute(
    'SELECT * FROM listings WHERE category = ? AND verified = 1 ORDER BY created_at DESC',
    [@category]
  )

  erb :category
end

# Post form - GET
get '/post' do
  @categories = CATEGORIES
  erb :post_form
end

# Post form - POST
post '/post' do
  title = (params['title'] || '').strip
  description = (params['description'] || '').strip
  category = params['category']
  price = params['price']
  price = price&.strip if price
  email = (params['email'] || '').strip
  location = (params['location'] || '').strip

  if title.nil? || title.empty? || email.nil? || email.empty?
    @error = "Title and email are required"
    @categories = CATEGORIES
    erb :post_form
  elsif !CATEGORIES.include?(category)
    @error = "Invalid category"
    @categories = CATEGORIES
    erb :post_form
  else
    token = SecureRandom.hex(16)

    # Handle price: empty string becomes nil
    price_value = (price && !price.empty?) ? price : nil

    $db.execute("INSERT INTO listings (title, description, category, price, email, location, token) VALUES (?, ?, ?, ?, ?, ?, ?)",
      [title, description, category, price_value, email, location, token])

    @verification_link = "#{request.base_url}/verify/#{token}"
    erb :confirmation
  end
end

# Verify listing
get '/verify/:token' do
  token = params[:token]

  listing = $db.execute('SELECT * FROM listings WHERE token = ?', [token]).first

  if listing.nil?
    @error = "Invalid verification token"
    not_found
  end

  if listing[7] == 1
    @message = "This listing has already been verified"
  else
    $db.execute('UPDATE listings SET verified = 1 WHERE token = ?', [token])
    @message = "Listing verified successfully!"
  end

  @listing_id = listing[0]
  erb :verified
end

# Listing detail
get '/listing/:id' do
  listing = $db.execute('SELECT * FROM listings WHERE id = ?', [params[:id]]).first

  if listing.nil? || listing[7] == 0
    @error = "Listing not found"
    not_found
  end

  @listing = listing
  erb :listing
end

# Search
get '/search' do
  query = params[:q]&.strip || ''

  if query.empty?
    @listings = $db.execute('SELECT * FROM listings WHERE verified = 1 ORDER BY created_at DESC')
  else
    @listings = $db.execute(
      "SELECT * FROM listings WHERE verified = 1 AND (title LIKE ? OR description LIKE ? OR location LIKE ?) ORDER BY created_at DESC",
      ["%#{query}%", "%#{query}%", "%#{query}%"]
    )
  end

  @query = query
  erb :search
end

# Delete listing
get '/delete/:id/:token' do
  id = params[:id]
  token = params[:token]

  listing = $db.execute('SELECT * FROM listings WHERE id = ? AND token = ?', [id, token]).first

  if listing.nil?
    @error = "Listing not found or invalid token"
    not_found
  end

  $db.execute('DELETE FROM listings WHERE id = ?', [id])

  @message = "Listing deleted successfully"
  erb :deleted
end

# Error handlers
not_found do
  if @error
    "<h1>404 - Page Not Found</h1><p>#{@error}</p><p><a href='/'>Back to homepage</a></p>"
  else
    "<h1>404 - Page Not Found</h1><p><a href='/'>Back to homepage</a></p>"
  end
end

error do
  "<h1>500 - Internal Server Error</h1><p>#{env['sinatra.error']&.message}</p><p><a href='/'>Back to homepage</a></p>"
end

__END__

@@ home
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Ralph - Classifieds</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 900px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    a:visited { color: #609; }
    a:hover { text-decoration: underline; }
    h1 { color: #800080; margin-bottom: 5px; }
    .subtitle { color: #666; margin-bottom: 30px; }
    .categories {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 15px;
      margin-bottom: 40px;
    }
    .category a {
      display: block;
      padding: 10px;
      background: #f4f4f4;
      border-radius: 4px;
      text-align: center;
    }
    .category a:hover { background: #e4e4e4; text-decoration: none; }
    .section-title {
      border-bottom: 2px solid #800080;
      padding-bottom: 5px;
      margin-bottom: 20px;
      color: #800080;
    }
    .listing {
      padding: 10px 0;
      border-bottom: 1px solid #eee;
    }
    .listing:last-child { border-bottom: none; }
    .listing-title { font-weight: bold; }
    .listing-meta { color: #666; font-size: 0.9em; margin-top: 3px; }
    .price { color: #006400; }
    .nav { margin-bottom: 20px; }
    .btn { display: inline-block; padding: 10px 20px; background: #800080; color: white; border-radius: 4px; }
    .btn:hover { text-decoration: none; background: #600060; }
    .search-box { margin-bottom: 20px; }
    .search-box input[type="text"] {
      padding: 8px;
      width: 300px;
      border: 1px solid #ccc;
      border-radius: 4px;
    }
    .search-box input[type="submit"] {
      padding: 8px 15px;
      background: #00c;
      color: white;
      border: none;
      border-radius: 4px;
      cursor: pointer;
    }
  </style>
</head>
<body>
  <h1>Ralph</h1>
  <p class="subtitle">Local classifieds</p>

  <div class="nav">
    <a href="/post" class="btn">Post a listing</a>
  </div>

  <div class="search-box">
    <form action="/search" method="GET">
      <input type="text" name="q" placeholder="Search listings..." value="">
      <input type="submit" value="Search">
    </form>
  </div>

  <h2 class="section-title">Categories</h2>
  <div class="categories">
    <% @categories.each do |cat| %>
      <div class="category">
        <a href="/category/<%= cat %>"><%= cat.capitalize %></a>
      </div>
    <% end %>
  </div>

  <h2 class="section-title">Recent Listings</h2>
  <% if @recent_listings.empty? %>
    <p>No listings yet. <a href="/post">Post the first one!</a></p>
  <% else %>
    <% @recent_listings.each do |l| %>
      <div class="listing">
        <div class="listing-title"><a href="/listing/<%= l[0] %>"><%= l[1] %></a></div>
        <div class="listing-meta">
          <% if l[4] %> <span class="price">R$ <%= l[4] %></span> | <% end %>
          <%= l[6] || 'Location not specified' %> | 
          <a href="/category/<%= l[3] %>"><%= l[3] %></a> | 
          <%= time_ago(l[10]) %>
        </div>
      </div>
    <% end %>
  <% end %>
</body>
</html>

@@ category
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title><%= @category.capitalize %> - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 900px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    a:visited { color: #609; }
    a:hover { text-decoration: underline; }
    h1 { color: #800080; }
    .listing { padding: 10px 0; border-bottom: 1px solid #eee; }
    .listing:last-child { border-bottom: none; }
    .listing-title { font-weight: bold; }
    .listing-meta { color: #666; font-size: 0.9em; margin-top: 3px; }
    .price { color: #006400; }
    .back { margin-bottom: 20px; }
    .btn { display: inline-block; padding: 10px 20px; background: #800080; color: white; border-radius: 4px; }
    .btn:hover { text-decoration: none; background: #600060; }
  </style>
</head>
<body>
  <div class="back">
    <a href="/" class="btn">← Back to homepage</a>
  </div>

  <h1><%= @category.capitalize %></h1>

  <% if @listings.empty? %>
    <p>No listings in this category yet. <a href="/post">Post the first one!</a></p>
  <% else %>
    <% @listings.each do |l| %>
      <div class="listing">
        <div class="listing-title"><a href="/listing/<%= l[0] %>"><%= l[1] %></a></div>
        <div class="listing-meta">
          <% if l[4] %> <span class="price">R$ <%= l[4] %></span> | <% end %>
          <%= l[6] || 'Location not specified' %> | <%= time_ago(l[10]) %>
        </div>
      </div>
    <% end %>
  <% end %>
</body>
</html>

@@ post_form
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Post a Listing - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 600px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    a:visited { color: #609; }
    h1 { color: #800080; }
    .form-group { margin-bottom: 15px; }
    label { display: block; font-weight: bold; margin-bottom: 5px; }
    input[type="text"], input[type="email"], textarea, select {
      width: 100%;
      padding: 8px;
      border: 1px solid #ccc;
      border-radius: 4px;
      box-sizing: border-box;
    }
    textarea { height: 100px; resize: vertical; }
    .btn {
      display: inline-block;
      padding: 10px 20px;
      background: #800080;
      color: white;
      border: none;
      border-radius: 4px;
      cursor: pointer;
      font-size: 16px;
    }
    .btn:hover { background: #600060; }
    .error { color: red; margin-bottom: 15px; padding: 10px; background: #fee; border-radius: 4px; }
    .back { margin-bottom: 20px; }
  </style>
</head>
<body>
  <div class="back">
    <a href="/" class="btn">← Cancel</a>
  </div>

  <h1>Post a Listing</h1>

  <% if @error %>
    <div class="error"><%= @error %></div>
  <% end %>

  <form method="POST" action="/post">
    <div class="form-group">
      <label for="title">Title *</label>
      <input type="text" id="title" name="title" required value="<%= params['title'] %>">
    </div>

    <div class="form-group">
      <label for="category">Category *</label>
      <select id="category" name="category" required>
        <% @categories.each do |cat| %>
          <option value="<%= cat %>" <%= params['category'] == cat ? 'selected' : '' %>><%= cat.capitalize %></option>
        <% end %>
      </select>
    </div>

    <div class="form-group">
      <label for="price">Price (optional, e.g., 100 or R$ 100)</label>
      <input type="text" id="price" name="price" value="<%= params['price'] %>">
    </div>

    <div class="form-group">
      <label for="location">Location</label>
      <input type="text" id="location" name="location" value="<%= params['location'] %>">
    </div>

    <div class="form-group">
      <label for="email">Email *</label>
      <input type="email" id="email" name="email" required value="<%= params['email'] %>">
    </div>

    <div class="form-group">
      <label for="description">Description</label>
      <textarea id="description" name="description"><%= params['description'] %></textarea>
    </div>

    <button type="submit" class="btn">Post Listing</button>
  </form>
</body>
</html>

@@ confirmation
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Listing Created - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 600px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    h1 { color: #006400; }
    .box {
      background: #efe;
      padding: 20px;
      border-radius: 8px;
      margin: 20px 0;
    }
    .link {
      background: #f4f4f4;
      padding: 15px;
      border-radius: 4px;
      word-break: break-all;
      font-family: monospace;
      font-size: 14px;
      margin: 15px 0;
    }
    .btn {
      display: inline-block;
      padding: 10px 20px;
      background: #800080;
      color: white;
      border-radius: 4px;
      margin-top: 20px;
    }
    .btn:hover { text-decoration: none; background: #600060; }
  </style>
</head>
<body>
  <h1>Listing Created!</h1>

  <div class="box">
    <p>Your listing has been created but is not yet visible to others.</p>
    <p><strong>Click the verification link below to verify and publish your listing:</strong></p>

    <div class="link"><a href="<%= @verification_link %>"><%= @verification_link %></a></div>

    <p>You can also bookmark this verification link to verify later or to delete your listing.</p>
  </div>

  <a href="/" class="btn">Back to Homepage</a>
</body>
</html>

@@ verified
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Verified - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 600px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    h1 { color: #006400; }
    .box {
      background: #efe;
      padding: 20px;
      border-radius: 8px;
      margin: 20px 0;
    }
    .btn {
      display: inline-block;
      padding: 10px 20px;
      background: #800080;
      color: white;
      border-radius: 4px;
      margin: 10px 10px 10px 0;
    }
    .btn:hover { text-decoration: none; background: #600060; }
  </style>
</head>
<body>
  <h1>Verified!</h1>
  
  <div class="box">
    <p><%= @message %></p>
  </div>

  <a href="/listing/<%= @listing_id %>" class="btn">View Your Listing</a>
  <a href="/" class="btn">Back to Homepage</a>
</body>
</html>

@@ listing
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title><%= @listing[1] %> - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 700px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    a:visited { color: #609; }
    h1 { color: #800080; margin-bottom: 5px; }
    .meta {
      color: #666;
      margin-bottom: 20px;
      font-size: 0.9em;
    }
    .price {
      color: #006400;
      font-size: 1.3em;
      font-weight: bold;
      margin: 15px 0;
    }
    .description {
      white-space: pre-wrap;
      line-height: 1.6;
      margin: 20px 0;
      padding: 15px;
      background: #f9f9f9;
      border-radius: 4px;
    }
    .info-row {
      margin: 10px 0;
      color: #333;
    }
    .info-label { font-weight: bold; color: #666; }
    .category-tag {
      display: inline-block;
      background: #e0e0ff;
      color: #400080;
      padding: 3px 10px;
      border-radius: 12px;
      font-size: 0.85em;
    }
    .back { margin-bottom: 20px; }
    .btn {
      display: inline-block;
      padding: 10px 20px;
      background: #800080;
      color: white;
      border-radius: 4px;
    }
    .btn:hover { text-decoration: none; background: #600060; }
    .delete-link {
      color: #c00;
      font-size: 0.9em;
      margin-top: 20px;
    }
  </style>
</head>
<body>
  <div class="back">
    <a href="/" class="btn">← Back to homepage</a>
  </div>

  <span class="category-tag"><%= @listing[3].capitalize %></span>
  <h1><%= @listing[1] %></h1>
  
  <div class="meta">
    Posted <%= time_ago(@listing[10]) %> | 
    Location: <%= @listing[6] || 'Not specified' %>
  </div>

  <% if @listing[4] %>
    <div class="price">R$ <%= @listing[4] %></div>
  <% end %>

  <% if @listing[2] && !@listing[2].empty? %>
    <div class="description"><%= @listing[2] %></div>
  <% end %>

  <div class="info-row">
    <span class="info-label">Contact:</span> 
    <a href="mailto:<%= @listing[5] %>"><%= @listing[5] %></a>
  </div>

  <a href="/delete/<%= @listing[0] %>/<%= @listing[9] %>" class="delete-link" 
     onclick="return confirm('Are you sure you want to delete this listing?')">
    Delete this listing
  </a>
</body>
</html>

@@ search
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Search: <%= @query %> - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 900px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    a:visited { color: #609; }
    a:hover { text-decoration: underline; }
    h1 { color: #800080; }
    .search-box { margin-bottom: 20px; }
    .search-box input[type="text"] {
      padding: 8px;
      width: 300px;
      border: 1px solid #ccc;
      border-radius: 4px;
    }
    .search-box input[type="submit"] {
      padding: 8px 15px;
      background: #00c;
      color: white;
      border: none;
      border-radius: 4px;
      cursor: pointer;
    }
    .listing { padding: 10px 0; border-bottom: 1px solid #eee; }
    .listing:last-child { border-bottom: none; }
    .listing-title { font-weight: bold; }
    .listing-meta { color: #666; font-size: 0.9em; margin-top: 3px; }
    .price { color: #006400; }
    .back { margin-bottom: 20px; }
    .btn { display: inline-block; padding: 10px 20px; background: #800080; color: white; border-radius: 4px; }
    .btn:hover { text-decoration: none; background: #600060; }
    .category-tag {
      display: inline-block;
      background: #e0e0ff;
      color: #400080;
      padding: 2px 8px;
      border-radius: 10px;
      font-size: 0.8em;
    }
  </style>
</head>
<body>
  <div class="back">
    <a href="/" class="btn">← Back to homepage</a>
  </div>

  <h1>Search</h1>

  <div class="search-box">
    <form action="/search" method="GET">
      <input type="text" name="q" placeholder="Search listings..." value="<%= @query %>">
      <input type="submit" value="Search">
    </form>
  </div>

  <% if @listings.empty? %>
    <p>No listings found matching "<%= @query %>".</p>
  <% else %>
    <p>Found <%= @listings.size %> listing<%= @listings.size != 1 ? 's' : '' %>:
    <% @listings.each do |l| %>
      <div class="listing">
        <div class="listing-title">
          <a href="/listing/<%= l[0] %>"><%= l[1] %></a>
          <span class="category-tag"><%= l[3] %></span>
        </div>
        <div class="listing-meta">
          <% if l[4] %> <span class="price">R$ <%= l[4] %></span> | <% end %>
          <%= l[6] || 'Location not specified' %> | <%= time_ago(l[10]) %>
        </div>
      </div>
    <% end %>
  <% end %>
</body>
</html>

@@ deleted
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Deleted - Ralph</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      background: white;
      margin: 0;
      padding: 20px;
      max-width: 600px;
      margin: 0 auto;
    }
    a { color: #00c; text-decoration: none; }
    h1 { color: #800080; }
    .box {
      background: #f4f4f4;
      padding: 20px;
      border-radius: 8px;
      margin: 20px 0;
    }
    .btn {
      display: inline-block;
      padding: 10px 20px;
      background: #800080;
      color: white;
      border-radius: 4px;
      margin-top: 20px;
    }
    .btn:hover { text-decoration: none; background: #600060; }
  </style>
</head>
<body>
  <h1>Listing Deleted</h1>
  
  <div class="box">
    <p><%= @message %></p>
  </div>

  <a href="/" class="btn">Back to Homepage</a>
</body>
</html>