require 'sqlite3'
require 'securerandom'

# Database setup
DB_FILE = 'ralph.db'
db = SQLite3::Database.new(DB_FILE)

# Create listings table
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
  );
SQL

# Seed data
seed_listings = [
  # community (5 listings)
  {
    category: 'community',
    listings: [
      { title: 'Grupo de corrida no Ibirapuera', description: 'Venha correr com nosso grupo todas as terças e quintas às 18h no Parque Ibirapuera. Todos os níveis são bem-vindos!', location: 'São Paulo, SP', email: 'corrida@example.com' },
      { title: 'Aulas de violão grátis', description: 'Ofereço aulas de violão para iniciantes aos sábados de manhã. Levem seu próprio instrumento.', location: 'Rio de Janeiro, RJ', email: 'violao@example.com' },
      { title: 'Voluntários para ONG animal', description: 'Procuramos pessoas dispostas a cuidar de animais resgatados. Experiência não necessária, apenas amor pelos animais.', location: 'Curitiba, PR', email: 'onganimais@example.com' },
      { title: 'Encontro de fotógrafos', description: 'Encontro mensal de fotógrafos amantes e profissionais para troca de experiências e passeios fotográficos pela cidade.', location: 'Belo Horizonte, MG', email: 'foto BH@example.com' },
      { title: 'Clube do livro - reunião semanal', description: 'Clube de livro se reúne toda quarta-feira às 19h. Cada mês escolhemos um novo título para discutir.', location: 'Porto Alegre, RS', email: 'livro poa@example.com' }
    ]
  },
  # housing (5 listings)
  {
    category: 'housing',
    listings: [
      { title: 'Apartamento 2 quartos - Copacabana', description: 'Apartamento bem localizado próximo à praia, 2 quartos, sala, cozinha, banheiro. Prédio com portaria 24h.', location: 'Rio de Janeiro, RJ', email: 'ap copacabana@example.com', price: 'R$ 2.500' },
      { title: 'Kitnet mobiliada centro', description: 'Kitnet compacta mobiliada, ideal para estudantes ou profissionais. Próximo ao metrô.', location: 'São Paulo, SP', email: 'kitnet sp@example.com', price: 'R$ 1.200' },
      { title: 'Casa 3 quartos com quintal', description: 'Casa espaçosa em bairro tranquilo, 3 quartos, sala ampla, cozinha, área de serviço e quintal.', location: 'Curitiba, PR', email: 'casa curitiba@example.com', price: 'R$ 1.800' },
      { title: 'Quarto em república estudantil', description: 'Quarto individual em república compartilhada com 4 estudantes. Contas inclusas.', location: 'Belo Horizonte, MG', email: 'republica bh@example.com', price: 'R$ 600' },
      { title: 'Cobertura duplex vista mar', description: 'Lindíssima cobertura duplex com vista para o mar, 3 suítes, varanda gourmet, churrasqueira.', location: 'Salvador, BA', email: 'cobertura salvador@example.com', price: 'R$ 4.500' }
    ]
  },
  # jobs (5 listings)
  {
    category: 'jobs',
    listings: [
      { title: 'Desenvolvedor Ruby Pleno', description: 'Buscamos desenvolvedor Ruby on Rails com experiência mínima de 2 anos. Trabalho remoto híbrido.', location: 'São Paulo, SP', email: 'dev ruby@example.com', price: 'R$ 8.000' },
      { title: 'Designer UX/UI remoto', description: 'Procuramos designer UX/UI criativo para projetos de produtos digitais. 100% remoto.', location: 'Brasília, DF', email: 'design ux@example.com', price: 'R$ 6.000' },
      { title: 'Gerente de restaurante', description: 'Restaurante tradicional busca gerente experiente para liderar equipe de atendimento e operações.', location: 'Fortaleza, CE', email: 'gerente restaurante@example.com', price: 'R$ 3.500' },
      { title: 'Professor de inglês', description: 'Escola de idiomas busca professor de inglês para aulas presenciais e online.', location: 'Recife, PE', email: 'prof ingles@example.com', price: 'R$ 2.500' },
      { title: 'Motorista de aplicativo', description: 'Oportunidade para motoristas de aplicativo na região de Manaus. Veículo próprio necessário.', location: 'Manaus, AM', email: 'motorista app@example.com', price: 'R$ 3.000' }
    ]
  },
  # for sale (5 listings)
  {
    category: 'for sale',
    listings: [
      { title: 'iPhone 14 Pro seminovo', description: 'iPhone 14 Pro 128GB, cor deep purple, excelente estado de conservação, com acessórios.', location: 'São Paulo, SP', email: 'iphone@example.com', price: 'R$ 4.500' },
      { title: 'Sofá 3 lugares cinza', description: 'Sofá de 3 lugares em tecido cinza chumbo, estruturalmente perfeito, poucas marcas de uso.', location: 'Rio de Janeiro, RJ', email: 'sofa@example.com', price: 'R$ 800' },
      { title: 'Bicicleta speed carbono', description: 'Bicicleta speed com quadro de carbono, Shimano 105, pneus em bom estado. Ideal para ciclismo.', location: 'Curitiba, PR', email: 'bike@example.com', price: 'R$ 3.200' },
      { title: 'Geladeira frost free', description: 'Geladeira frost free 2 portas, 375 litros, branca, em perfeito funcionamento.', location: 'Salvador, BA', email: 'geladeira@example.com', price: 'R$ 1.500' },
      { title: 'Violão Takamine usado', description: 'Violão Takamine acústico ótimo estado, vem com capo e estojo. Som excelente.', location: 'Porto Alegre, RS', email: 'violao@example.com', price: 'R$ 2.000' }
    ]
  },
  # services (5 listings)
  {
    category: 'services',
    listings: [
      { title: 'Eletricista 24 horas', description: 'Serviços de eletricista residencial e comercial, disponível 24 horas para emergências.', location: 'São Paulo, SP', email: 'eletricista@example.com' },
      { title: 'Faxineira diarista', description: 'Diária de limpeza residencial, experiência 5 anos, material próprio. Atendo zona sul.', location: 'Rio de Janeiro, RJ', email: 'diarista@example.com' },
      { title: 'Personal trainer domicílio', description: 'Aulas de personal trainer na sua casa, equipamentos portáteis incluídos. Plano personalizado.', location: 'Brasília, DF', email: 'personal@example.com' },
      { title: 'Aulas particulares matemática', description: 'Professor de matemática com 10 anos de experiência, aulas do fundamental ao universitário.', location: 'Belo Horizonte, MG', email: 'matematica@example.com' },
      { title: 'Fotógrafo eventos', description: 'Fotógrafo profissional para casamentos, aniversários e eventos corporativos. Álbum digital incluso.', location: 'Fortaleza, CE', email: 'fotografo evento@example.com' }
    ]
  },
  # gigs (5 listings)
  {
    category: 'gigs',
    listings: [
      { title: 'Freelancer edição de vídeo', description: 'Edição de vídeos para YouTube, Instagram e conteúdo corporativo. Motion graphics incluso.', location: 'São Paulo, SP', email: 'video editor@example.com', price: 'R$ 150/hora' },
      { title: 'Garçom para evento', description: 'Garçom experiente disponível para eventos, casamentos e festas. Uniforme próprio.', location: 'Rio de Janeiro, RJ', email: 'garçom@example.com', price: 'R$ 200/dia' },
      { title: 'Montador de móveis', description: 'Montagem e desmontagem de móveis planejados e móveis IKEA. Rápido e cuidadoso.', location: 'Curitiba, PR', email: 'montador@example.com', price: 'R$ 100/móvel' },
      { title: 'DJ para festa', description: 'DJ profissional para festas, com kit completo e iluminação. Playlist personalizada.', location: 'Salvador, BA', email: 'dj festa@example.com', price: 'R$ 500/evento' },
      { title: 'Pintor residencial', description: 'Serviços de pintura interna e externa, texturas e acabamentos. Material incluso quando solicitado.', location: 'Recife, PE', email: 'pintor@example.com', price: 'R$ 80/m²' }
    ]
  }
]

# Insert seed data (all pre-verified)
seed_listings.each do |category_data|
  category_data[:listings].each do |listing|
    token = SecureRandom.hex(16)
    db.execute(
      'INSERT INTO listings (title, description, category, price, email, location, verified, token) VALUES (?, ?, ?, ?, ?, ?, 1, ?)',
      [
        listing[:title],
        listing[:description],
        category_data[:category],
        listing[:price],
        listing[:email],
        listing[:location],
        token
      ]
    )
  end
end

puts "Seed completed! Inserted #{seed_listings.sum { |c| c[:listings].length }} listings into #{DB_FILE}"
puts "Categories: #{seed_listings.map { |c| c[:category] }.join(', ')}"