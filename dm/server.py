from flask import Flask, request, send_file, jsonify
import pandas as pd
import io
import json
from flask_cors import CORS
import re

app = Flask(__name__)
CORS(app, resources={r"/*": {"origins": "*"}})  # Enable CORS for all routes with explicit permissions

@app.route('/convert', methods=['POST'])
def convert_to_excel():
    try:
        data = request.json.get('data')
        fmt = request.json.get('format').lower()

        if not data:
            return {'error': 'No data provided'}, 400

        # Clean markdown code blocks
        data = data.strip()
        if data.startswith('```'):
            # Remove start block like ```csv or ```json
            data = re.sub(r'^```[a-zA-Z]*\n', '', data)
            # Remove end block ```
            data = re.sub(r'\n```$', '', data)
        
        print(f"Processing {fmt} data...") # Debug log

        if fmt == 'csv':
            # Read CSV data from string
            try:
                df = pd.read_csv(io.StringIO(data))
            except Exception as e:
                print(f"CSV Parse Error: {e}")
                return {'error': f'Invalid CSV format: {str(e)}'}, 400
        elif fmt == 'json':
            # Read JSON data from string
            try:
                # Try parsing as standard JSON
                json_data = json.loads(data)
                
                # Check if it's a list of dicts (standard) or a dict with a key
                if isinstance(json_data, dict):
                    # Try to find a list inside the dict
                    keys = [k for k in json_data.keys() if isinstance(json_data[k], list)]
                    if keys:
                        # Use the first list found
                        df = pd.DataFrame(json_data[keys[0]])
                    else:
                        # Treat single dict as one record
                        df = pd.DataFrame([json_data])
                else:
                     df = pd.DataFrame(json_data)

            except Exception as e:
                 # If it fails, try manual cleanup or strict mode
                print(f"JSON Parse Error: {e}") 
                return {'error': f'Invalid JSON format. Ensure valid JSON structure: {str(e)}'}, 400
        else:
            return {'error': 'Unsupported format'}, 400

        # Convert to Excel
        output = io.BytesIO()
        with pd.ExcelWriter(output, engine='openpyxl') as writer:
            df.to_excel(writer, index=False, sheet_name='Dataset')
        
        output.seek(0)
        
        return send_file(
            output,
            mimetype='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            as_attachment=True,
            download_name='dataset.xlsx'
        )

    except Exception as e:
        print(f"Server Error: {e}")
        return {'error': str(e)}, 500

@app.route('/clean', methods=['POST'])
def clean_dataset():
    try:
        if 'file' not in request.files:
            return jsonify({'error': 'No file uploaded'}), 400
        
        file = request.files['file']
        filename = file.filename.lower()
        
        # Determine file type and read
        try:
            if filename.endswith('.csv'):
                df = pd.read_csv(file)
            elif filename.endswith('.json'):
                df = pd.read_json(file)
            elif filename.endswith('.xlsx') or filename.endswith('.xls'):
                df = pd.read_excel(file)
            else:
                return jsonify({'error': 'Unsupported file format'}), 400
        except Exception as e:
             return jsonify({'error': f'Error reading file: {str(e)}'}), 400

        # --- AI Agent Cleaning Logic (Pandas Simulation) ---
        original_shape = df.shape
        stats = {
            "original_rows": int(original_shape[0]),
            "original_cols": int(original_shape[1]),
            "duplicates_removed": 0,
            "missing_values_removed": 0,
            "cols_cleaned": 0
        }

        # 1. Remove Duplicates
        initial_rows = len(df)
        df.drop_duplicates(inplace=True)
        stats["duplicates_removed"] = initial_rows - len(df)

        # 2. Handle Correct Entries / Formatting
        # Strip whitespace from string columns
        for col in df.select_dtypes(['object']):
            df[col] = df[col].apply(lambda x: x.strip() if isinstance(x, str) else x)
            stats["cols_cleaned"] += 1
        
        # 3. Remove Missing Values (Simple Drop strategy as requested)
        # We could also use ffill or fillna(0) but 'removes missing values' usually means dropna
        rows_before_na = len(df)
        df.dropna(inplace=True) 
        stats["missing_values_removed"] = rows_before_na - len(df)
        
        stats["final_rows"] = int(df.shape[0])

        # Return the cleaned file
        output = io.BytesIO()
        # Default to Excel for the clean version as it's the requested "Tool" format
        with pd.ExcelWriter(output, engine='openpyxl') as writer:
            df.to_excel(writer, index=False, sheet_name='CleanedData')
        
        output.seek(0)
        
        # We return the file, but we also want to send stats. 
        # Making a multipart response is hard.
        # So we will return JSON stats in a header? Or just return the file and let the user trust it?
        # A better way is to encoding the file in base64 in a JSON response so we can include stats.
        import base64
        file_b64 = base64.b64encode(output.getvalue()).decode('utf-8')
        
        return jsonify({
            'status': 'success',
            'stats': stats,
            'file_data': file_b64,
            'filename': 'cleaned_dataset.xlsx'
        })

    except Exception as e:
        print(f"Cleaning Error: {e}")
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    app.run(debug=False, port=5000, threaded=True)
