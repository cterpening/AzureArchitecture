#!/usr/bin/env python3
"""
Task Processor Example

This script demonstrates a typical batch task that processes data files.
It can be used as a template for custom batch processing tasks.
"""

import os
import sys
import json
import time
import argparse
from datetime import datetime, timezone


def process_file(input_path: str, output_path: str, operation: str) -> dict:
    """
    Process a single file.
    
    Args:
        input_path: Path to input file
        output_path: Path to output file
        operation: Operation to perform
    
    Returns:
        Dictionary with processing results
    """
    start_time = time.time()
    
    print(f"Processing file: {input_path}")
    print(f"Operation: {operation}")
    
    try:
        # Read input file
        with open(input_path, 'r') as f:
            data = f.read()
        
        # Perform operation
        if operation == 'uppercase':
            result = data.upper()
        elif operation == 'lowercase':
            result = data.lower()
        elif operation == 'reverse':
            result = data[::-1]
        elif operation == 'wordcount':
            word_count = len(data.split())
            result = f"Word count: {word_count}\n"
        else:
            result = data
        
        # Write output file
        with open(output_path, 'w') as f:
            f.write(result)
        
        elapsed_time = time.time() - start_time
        
        return {
            'status': 'success',
            'input_file': input_path,
            'output_file': output_path,
            'operation': operation,
            'elapsed_time': elapsed_time,
            'timestamp': datetime.now(timezone.utc).replace(tzinfo=None).isoformat()
        }
    
    except Exception as e:
        elapsed_time = time.time() - start_time
        
        return {
            'status': 'error',
            'input_file': input_path,
            'output_file': output_path,
            'operation': operation,
            'error': str(e),
            'elapsed_time': elapsed_time,
            'timestamp': datetime.now(timezone.utc).replace(tzinfo=None).isoformat()
        }


def process_batch(input_dir: str, output_dir: str, operation: str) -> list:
    """
    Process all files in a directory.
    
    Args:
        input_dir: Input directory path
        output_dir: Output directory path
        operation: Operation to perform
    
    Returns:
        List of processing results
    """
    results = []
    
    # Create output directory if it doesn't exist
    os.makedirs(output_dir, exist_ok=True)
    
    # Process each file
    for filename in os.listdir(input_dir):
        input_path = os.path.join(input_dir, filename)
        
        # Skip directories
        if os.path.isdir(input_path):
            continue
        
        output_path = os.path.join(output_dir, f"processed_{filename}")
        
        result = process_file(input_path, output_path, operation)
        results.append(result)
    
    return results


def main():
    """Main execution function."""
    parser = argparse.ArgumentParser(
        description='Process files in batch'
    )
    parser.add_argument(
        '--input',
        required=True,
        help='Input file or directory'
    )
    parser.add_argument(
        '--output',
        required=True,
        help='Output file or directory'
    )
    parser.add_argument(
        '--operation',
        default='uppercase',
        choices=['uppercase', 'lowercase', 'reverse', 'wordcount'],
        help='Operation to perform'
    )
    parser.add_argument(
        '--results-file',
        help='Path to save results JSON'
    )
    
    args = parser.parse_args()
    
    print("=" * 80)
    print("Task Processor")
    print("=" * 80)
    print(f"Input: {args.input}")
    print(f"Output: {args.output}")
    print(f"Operation: {args.operation}")
    print(f"Start time: {datetime.now(timezone.utc).replace(tzinfo=None).isoformat()}")
    print("=" * 80)
    
    # Process files
    if os.path.isfile(args.input):
        # Single file processing
        result = process_file(args.input, args.output, args.operation)
        results = [result]
    elif os.path.isdir(args.input):
        # Batch processing
        results = process_batch(args.input, args.output, args.operation)
    else:
        print(f"Error: Input path does not exist: {args.input}")
        sys.exit(1)
    
    # Print summary
    print("\n" + "=" * 80)
    print("Processing Summary")
    print("=" * 80)
    
    success_count = sum(1 for r in results if r['status'] == 'success')
    error_count = sum(1 for r in results if r['status'] == 'error')
    total_time = sum(r['elapsed_time'] for r in results)
    
    print(f"Total files: {len(results)}")
    print(f"Successful: {success_count}")
    print(f"Errors: {error_count}")
    print(f"Total time: {total_time:.2f} seconds")
    if results:
        print(f"Average time: {total_time / len(results):.2f} seconds")
    
    # Print errors if any
    if error_count > 0:
        print("\nErrors:")
        for result in results:
            if result['status'] == 'error':
                print(f"  {result['input_file']}: {result['error']}")
    
    # Save results to file if requested
    if args.results_file:
        with open(args.results_file, 'w') as f:
            json.dump(results, f, indent=2)
        print(f"\nResults saved to: {args.results_file}")
    
    print("=" * 80)
    print(f"End time: {datetime.now(timezone.utc).replace(tzinfo=None).isoformat()}")
    print("=" * 80)
    
    # Exit with error code if any processing failed
    sys.exit(1 if error_count > 0 else 0)


if __name__ == '__main__':
    main()

# Made with Bob
