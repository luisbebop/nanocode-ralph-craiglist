# ralph

A simple Craigslist-like classified ads website built using a modified version of [nanocode](https://github.com/luisbebop/nanocode), forked by luisbebop.

## About

This project was created using nanocode - a minimal Claude Code alternative. The nanocode version here has been modified to use a custom LLM API endpoint (glm-4.7-fp8).

## Features

- 6 categories: community, housing, jobs, for sale, services, gigs
- Email verification for listings
- Search functionality
- SQLite persistent storage
- Craigslist-inspired minimal UI
- Brazilian cities seed data

## Tech Stack

- **Backend**: Ruby 3.4.5 + Sinatra 4.1.1
- **Database**: SQLite3
- **Frontend**: Inline HTML/CSS + jQuery (CDN)
- **Templates**: ERB (inline)

## Usage

```bash
# Install dependencies
bundle install

# Seed sample data (30 Brazilian listings)
ruby seed.rb

# Run the app
ruby app.rb

# Visit http://localhost:4567
```

## Routes

| Route | Method | Description |
|-------|--------|-------------|
| `/` | GET | Homepage with categories + recent listings |
| `/category/:name` | GET | List verified ads in category |
| `/post` | GET/POST | Create new listing |
| `/verify/:token` | GET | Verify listing by token |
| `/listing/:id` | GET | View single listing |
| `/search` | GET | Search verified listings |
| `/delete/:id/:token` | GET | Delete listing |

## Testing

```bash
bundle exec ruby test_app.rb
```

## Reproducing from Scratch

If you want to reproduce this project using nanocode:

1. Delete `progress.txt` and the Ruby files (`app.rb`, `seed.rb`, `test_app.rb`, `ralph.db`, `Gemfile`, `Gemfile.lock`)
2. Keep only `PRD.md` and `nanocode.py`
3. Run nanocode and use this prompt:

```
1. Read the PRD.md and progress.txt file.
2. Find the next incomplete task and implement it.
3. Commit your changes.
4. Update progress.txt with what you did.
ONLY DO ONE STEP AT A TIME. EXIT WHEN FINISHED.
```

Repeat the prompt until all tasks are complete.

## About nanocode

The `nanocode.py` file is a minimal Claude Code alternative - single Python file, zero dependencies, ~250 lines. Tools available: `read`, `write`, `edit`, `glob`, `grep`, `bash`.

```bash
export OPENAI_API_KEY="your-key"
python nanocode.py
```

## License

MIT
