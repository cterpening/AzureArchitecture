#!/bin/bash

#
# Terraform Cleanup Script
# Recursively removes Terraform temporary files and directories
#
# Usage:
#   ./cleanup-terraform.sh [path] [--dry-run]
#
# Arguments:
#   path      - Root path to start cleaning (default: current directory)
#   --dry-run - Show what would be deleted without actually deleting
#
# Examples:
#   ./cleanup-terraform.sh
#   ./cleanup-terraform.sh /path/to/project
#   ./cleanup-terraform.sh --dry-run
#   ./cleanup-terraform.sh /path/to/project --dry-run
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
GRAY='\033[0;90m'
NC='\033[0m' # No Color

# Parse arguments
SEARCH_PATH="${1:-.}"
DRY_RUN=false

if [[ "$1" == "--dry-run" ]] || [[ "$2" == "--dry-run" ]]; then
    DRY_RUN=true
fi

if [[ "$1" == "--dry-run" ]]; then
    SEARCH_PATH="."
fi

echo -e "${CYAN}Terraform Cleanup Script${NC}"
echo -e "${CYAN}========================${NC}"
echo ""
echo -e "${YELLOW}Scanning path: $SEARCH_PATH${NC}"
echo ""

if [[ "$DRY_RUN" == true ]]; then
    echo -e "${MAGENTA}DRY RUN MODE: No files will be deleted${NC}"
    echo ""
fi

# Initialize counters
total_removed=0
total_size=0

# Function to format size
format_size() {
    local size=$1
    if (( size > 1048576 )); then
        echo "$(awk "BEGIN {printf \"%.2f\", $size/1048576}") MB"
    else
        echo "$(awk "BEGIN {printf \"%.2f\", $size/1024}") KB"
    fi
}

# Function to get directory size
get_dir_size() {
    local dir=$1
    if [[ -d "$dir" ]]; then
        du -sb "$dir" 2>/dev/null | cut -f1 || echo "0"
    else
        echo "0"
    fi
}

# Function to remove item
remove_item() {
    local item=$1
    local item_type=$2
    local size=0
    
    if [[ "$item_type" == "directory" ]]; then
        size=$(get_dir_size "$item")
    else
        size=$(stat -f%z "$item" 2>/dev/null || stat -c%s "$item" 2>/dev/null || echo "0")
    fi
    
    local size_display=$(format_size $size)
    
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "  ${MAGENTA}[WHATIF]${NC} Would remove: $item ($size_display)"
    else
        if rm -rf "$item" 2>/dev/null; then
            echo -e "  ${GREEN}[REMOVED]${NC} $item ($size_display)"
            ((total_removed++))
            ((total_size+=size))
        else
            echo -e "  ${RED}[ERROR]${NC} Failed to remove: $item"
        fi
    fi
}

# Clean .terraform directories
echo -e "${GRAY}Searching for .terraform directories...${NC}"
count=0
while IFS= read -r -d '' dir; do
    ((count++))
    remove_item "$dir" "directory"
done < <(find "$SEARCH_PATH" -type d -name ".terraform" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Clean .terraform.lock.hcl files
echo -e "${GRAY}Searching for .terraform.lock.hcl files...${NC}"
count=0
while IFS= read -r -d '' file; do
    ((count++))
    remove_item "$file" "file"
done < <(find "$SEARCH_PATH" -type f -name ".terraform.lock.hcl" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Clean terraform.tfstate files
echo -e "${GRAY}Searching for terraform.tfstate files...${NC}"
count=0
while IFS= read -r -d '' file; do
    ((count++))
    remove_item "$file" "file"
done < <(find "$SEARCH_PATH" -type f -name "terraform.tfstate" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Clean terraform.tfstate.backup files
echo -e "${GRAY}Searching for terraform.tfstate.backup files...${NC}"
count=0
while IFS= read -r -d '' file; do
    ((count++))
    remove_item "$file" "file"
done < <(find "$SEARCH_PATH" -type f -name "terraform.tfstate.backup" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Clean .terraform.tfstate.lock.info files
echo -e "${GRAY}Searching for .terraform.tfstate.lock.info files...${NC}"
count=0
while IFS= read -r -d '' file; do
    ((count++))
    remove_item "$file" "file"
done < <(find "$SEARCH_PATH" -type f -name ".terraform.tfstate.lock.info" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Clean crash.log files
echo -e "${GRAY}Searching for crash.log files...${NC}"
count=0
while IFS= read -r -d '' file; do
    ((count++))
    remove_item "$file" "file"
done < <(find "$SEARCH_PATH" -type f -name "crash.log" -print0 2>/dev/null)

if [[ $count -eq 0 ]]; then
    echo -e "  ${GRAY}No items found${NC}"
fi
echo ""

# Summary
echo -e "${CYAN}========================${NC}"
if [[ "$DRY_RUN" == true ]]; then
    echo -e "${MAGENTA}WhatIf Mode: No files were actually deleted${NC}"
else
    total_size_display=$(format_size $total_size)
    echo -e "${GREEN}Cleanup complete!${NC}"
    echo -e "${GREEN}Total items removed: $total_removed${NC}"
    echo -e "${GREEN}Total space freed: $total_size_display${NC}"
fi
echo ""

# Made with Bob
