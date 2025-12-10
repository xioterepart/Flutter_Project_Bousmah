import os
import shutil

# --- Configuration for the new Kaggle Dataset ---
# Base path where the dataset folders are located (relative to where you run the script)
# Based on your image, the root folder is 'fruit_dataset'
BASE_PATH = "fruit_dataset" 

# The top-level folders extracted from the Kaggle ZIP
TRAIN_KAGGLE_ROOT = os.path.join(BASE_PATH, "Train File", "Train File")
TEST_KAGGLE_ROOT = os.path.join(BASE_PATH, "Test File", "Test File")

# Desired final folder names (these will be created and populated)
TRAIN_FINAL_DIR = os.path.join(BASE_PATH, "train")
VAL_FINAL_DIR = os.path.join(BASE_PATH, "val")

# --- Helper Functions ---

def move_contents_up(source_root, destination_root):
    """Moves all files and folders from a source to a destination."""
    if not os.path.exists(source_root):
        print(f"  Source directory not found: {source_root}. Skipping.")
        return False
        
    print(f"  Moving contents from {source_root} to {destination_root}...")
    os.makedirs(destination_root, exist_ok=True)
    
    for item in os.listdir(source_root):
        source_item = os.path.join(source_root, item)
        dest_item = os.path.join(destination_root, item)
        try:
            shutil.move(source_item, dest_item)
        except Exception as e:
            print(f"    Error moving {item}: {e}")
    
    # Remove the now empty duplicate folders
    os.rmdir(source_root)
    if os.path.exists(os.path.dirname(source_root)):
         # Check if the parent is now empty (e.g., 'Train File') and remove it
         if not os.listdir(os.path.dirname(source_root)):
            os.rmdir(os.path.dirname(source_root))
            
    print(f"  Contents moved successfully. Final location: {destination_root}")
    return True

def reorganize_split(root_dir):
    """Creates images/labels subfolders and moves files into them."""
    if not os.path.exists(root_dir):
        print(f"  Final directory not found: {root_dir}. Cannot reorganize.")
        return

    print(f"  Reorganizing split in: {root_dir}")
    
    images_target = os.path.join(root_dir, "images")
    labels_target = os.path.join(root_dir, "labels")
    
    os.makedirs(images_target, exist_ok=True)
    os.makedirs(labels_target, exist_ok=True)
    
    image_count = 0
    label_count = 0
    
    for filename in os.listdir(root_dir):
        source_file = os.path.join(root_dir, filename)
        
        # Skip the newly created images/labels folders
        if filename in ["images", "labels"]:
            continue
            
        if filename.endswith((".jpg", ".jpeg", ".png")):
            shutil.move(source_file, os.path.join(images_target, filename))
            image_count += 1
        elif filename.endswith(".txt"):
            shutil.move(source_file, os.path.join(labels_target, filename))
            label_count += 1
            
    print(f"    Moved {image_count} image files to {images_target}.")
    print(f"    Moved {label_count} label files to {labels_target}.")
    
    if image_count > 0 and label_count > 0:
        print("  ✅ Reorganization successful.")
    else:
        print("  ⚠️ Warning: Did not find both images and labels. Check content.")


# --- Execution ---
if __name__ == "__main__":
    print("Starting data reorganization for Kaggle YOLOv8 structure...")
    
    # 1. Fix the double-folder paths and rename them to standard 'train' and 'val'
    move_contents_up(TRAIN_KAGGLE_ROOT, TRAIN_FINAL_DIR)
    move_contents_up(TEST_KAGGLE_ROOT, VAL_FINAL_DIR)
    
    # 2. Reorganize the files into the required 'images' and 'labels' subfolders
    reorganize_split(TRAIN_FINAL_DIR)
    reorganize_split(VAL_FINAL_DIR)
    
    print("\nData reorganization complete.")
    print("\nNext Steps:")
    print("1. Ensure 'new_fruit.yaml' is updated (see below).")
    print("2. Run the training command.")

    # Print the final recommended YAML to ensure the user has the correct paths
    print("\n--- Recommended 'new_fruit.yaml' ---")
    print("path: fruit_dataset/")
    print("train: train/")
    print("val: val/")
    print("nc: 10")
    print("names: ['Banana', 'Jackfruit', 'Mango', 'Litchi', 'Hog Plum', 'Papaya', 'Grapes', 'Apple', 'Orange', 'Guava']")