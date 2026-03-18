#!/bin/bash
set -e

# ─── Coach Agent Template — Deployment Script ─────────────────────────────────
# Usage: ./deploy.sh [deploy|seed|build|rebuild|backup|restore|help]

# ─── Colors ─────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

PROJECT_NAME="coach-agent"
BACKUP_DIR="backups"
CHROMA_HEALTH_URL="http://localhost:8003/api/v1/heartbeat"
CHROMA_MAX_WAIT=120
DOCS_FOLDER="docs/knowledge"

# ─── Helper Functions ───────────────────────────────────────────────────────

info()    { echo -e "${CYAN}[INFO]${NC} $1"; }
success() { echo -e "${GREEN}[OK]${NC} $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; }

check_docker() {
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed or not in PATH."
        exit 1
    fi
    if ! docker info &> /dev/null 2>&1; then
        error "Docker daemon is not running. Please start Docker."
        exit 1
    fi
    success "Docker is running."
}

check_env() {
    if [ ! -f .env ]; then
        error ".env file not found. Copy .env.example to .env and fill in your values."
        echo "  cp .env.example .env"
        exit 1
    fi
    success ".env file found."
}

check_docs() {
    if [ ! -d "$DOCS_FOLDER" ] || [ -z "$(ls -A $DOCS_FOLDER 2>/dev/null)" ]; then
        error "$DOCS_FOLDER/ folder is missing or empty."
        exit 1
    fi
    local count
    count=$(ls -1 $DOCS_FOLDER/*.md 2>/dev/null | wc -l)
    success "Found $count knowledge documents in $DOCS_FOLDER/."
}

check_config() {
    if [ ! -f "config/coach.sample.json" ]; then
        warn "config/coach.sample.json not found. Using default configuration."
    else
        success "Coach configuration found."
    fi
}

wait_for_chromadb() {
    info "Waiting for ChromaDB to be ready..."
    local elapsed=0
    while [ $elapsed -lt $CHROMA_MAX_WAIT ]; do
        if curl -s "$CHROMA_HEALTH_URL" > /dev/null 2>&1; then
            success "ChromaDB is ready."
            return 0
        fi
        sleep 2
        elapsed=$((elapsed + 2))
        echo -n "."
    done
    echo ""
    error "ChromaDB did not become ready within ${CHROMA_MAX_WAIT}s."
    exit 1
}

print_status() {
    echo ""
    echo -e "${GREEN}════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}  $PROJECT_NAME — Deployment Complete${NC}"
    echo -e "${GREEN}════════════════════════════════════════════════${NC}"
    echo ""
    echo -e "  Frontend:  ${CYAN}http://localhost:3003${NC}"
    echo -e "  ChromaDB:  ${CYAN}http://localhost:8003${NC}"
    echo ""
}

# ─── Commands ───────────────────────────────────────────────────────────────

cmd_deploy() {
    info "Starting full deployment..."
    echo ""

    check_docker
    check_env
    check_docs
    check_config

    info "Building Docker images..."
    docker compose build
    success "Images built."

    info "Starting ChromaDB..."
    docker compose up -d chromadb
    wait_for_chromadb

    info "Running document seeding (embedding into ChromaDB)..."
    docker compose run --rm seed
    success "Documents seeded."

    info "Starting frontend..."
    docker compose up -d frontend
    success "Frontend started."

    print_status
}

cmd_seed() {
    info "Re-seeding documents into ChromaDB..."
    echo ""

    check_docker
    check_env
    check_docs

    # Ensure ChromaDB is running
    if ! curl -s "$CHROMA_HEALTH_URL" > /dev/null 2>&1; then
        info "ChromaDB is not running. Starting it..."
        docker compose up -d chromadb
        wait_for_chromadb
    else
        success "ChromaDB is already running."
    fi

    info "Running seed operation..."
    docker compose run --rm seed
    success "Documents re-seeded successfully."

    local count
    count=$(ls -1 $DOCS_FOLDER/*.md 2>/dev/null | wc -l)
    info "$count documents processed."
}

cmd_build() {
    info "Building Docker images..."
    echo ""

    check_docker

    docker compose build
    success "Docker images built successfully."
}

cmd_rebuild() {
    info "Full rebuild: stopping services, rebuilding from scratch, redeploying..."
    echo ""

    check_docker
    check_env
    check_docs
    check_config

    info "Stopping all services..."
    docker compose down
    success "Services stopped."

    info "Rebuilding images (no cache)..."
    docker compose build --no-cache
    success "Images rebuilt."

    info "Starting ChromaDB..."
    docker compose up -d chromadb
    wait_for_chromadb

    info "Running document seeding..."
    docker compose run --rm seed
    success "Documents seeded."

    info "Starting frontend..."
    docker compose up -d frontend
    success "Frontend started."

    print_status
}

cmd_backup() {
    info "Creating backup..."
    echo ""

    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_file="${BACKUP_DIR}/${PROJECT_NAME}_backup_${timestamp}.tar.gz"

    mkdir -p "$BACKUP_DIR"

    local files_to_backup=""

    if [ -d chromadb ]; then
        files_to_backup="$files_to_backup chromadb"
    else
        warn "chromadb/ directory not found — skipping vector database backup."
    fi

    if [ -d "$DOCS_FOLDER" ]; then
        files_to_backup="$files_to_backup $DOCS_FOLDER"
    else
        warn "$DOCS_FOLDER/ directory not found — skipping documents backup."
    fi

    if [ -d "config" ]; then
        files_to_backup="$files_to_backup config"
    else
        warn "config/ directory not found — skipping config backup."
    fi

    if [ -f .env ]; then
        files_to_backup="$files_to_backup .env"
    else
        warn ".env file not found — skipping."
    fi

    if [ -z "$files_to_backup" ]; then
        error "Nothing to backup."
        exit 1
    fi

    info "Backing up:$files_to_backup"
    tar -czf "$backup_file" $files_to_backup

    local size
    size=$(du -h "$backup_file" | cut -f1)
    success "Backup created: $backup_file ($size)"
}

cmd_restore() {
    local backup_file="$1"

    if [ -z "$backup_file" ]; then
        echo ""
        info "Available backups:"
        if [ -d "$BACKUP_DIR" ] && [ -n "$(ls -A $BACKUP_DIR 2>/dev/null)" ]; then
            ls -lh "$BACKUP_DIR"/*.tar.gz 2>/dev/null | awk '{print "  " $NF " (" $5 ")"}'
            echo ""
            error "Usage: ./deploy.sh restore <backup-file>"
        else
            warn "No backups found in $BACKUP_DIR/"
        fi
        exit 1
    fi

    if [ ! -f "$backup_file" ]; then
        error "Backup file not found: $backup_file"
        exit 1
    fi

    info "Restoring from: $backup_file"
    echo ""

    warn "This will overwrite current chromadb/, $DOCS_FOLDER/, config/, and .env"
    read -p "Continue? (y/N): " confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        info "Restore cancelled."
        exit 0
    fi

    info "Stopping services..."
    docker compose down 2>/dev/null || true

    info "Extracting backup..."
    tar -xzf "$backup_file"
    success "Backup restored."

    info "Restarting services..."
    docker compose up -d chromadb
    wait_for_chromadb
    docker compose up -d frontend
    success "Services restarted."

    print_status
}

cmd_help() {
    echo ""
    echo -e "${CYAN}$PROJECT_NAME — Deployment Script${NC}"
    echo ""
    echo "Usage: ./deploy.sh <command>"
    echo ""
    echo "Commands:"
    echo "  deploy    Full deployment: build, start ChromaDB, seed docs, start frontend"
    echo "  seed      Re-embed documents into ChromaDB (after adding/editing docs)"
    echo "  build     Build Docker images without starting services"
    echo "  rebuild   Stop, rebuild from scratch (no cache), and redeploy"
    echo "  backup    Export ChromaDB data, docs, config, and .env to timestamped archive"
    echo "  restore   Restore from a backup archive (provide file path as argument)"
    echo "  help      Show this help message"
    echo ""
    echo "Examples:"
    echo "  ./deploy.sh deploy"
    echo "  ./deploy.sh seed"
    echo "  ./deploy.sh backup"
    echo "  ./deploy.sh restore backups/${PROJECT_NAME}_backup_20260224_120000.tar.gz"
    echo ""
}

# ─── Main ───────────────────────────────────────────────────────────────────

case "${1:-help}" in
    deploy)  cmd_deploy ;;
    seed)    cmd_seed ;;
    build)   cmd_build ;;
    rebuild) cmd_rebuild ;;
    backup)  cmd_backup ;;
    restore) cmd_restore "$2" ;;
    help)    cmd_help ;;
    *)
        error "Unknown command: $1"
        cmd_help
        exit 1
        ;;
esac
