# YOLOv8 Model Evaluation, Confusion Matrix & Error Analysis Report

**Project:** CleanOps — An AI-Powered Application for Waste Reporting & Smart Cleaning Management  
**Package:** 02 — Core AI Pipeline, Evaluation & Resident UI  
**Model:** YOLOv8n  
**Dataset:** TACO — CleanOps 5-Class Dataset  
**Evaluation Split:** Test  
**Target Classes:** Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash  
**Evaluation Type:** Model Performance Evaluation and Error Analysis

---

## 1. Executive Summary

This report presents a comprehensive evaluation of the trained YOLOv8n waste-detection model developed for the CleanOps project.

The evaluation measures the model's ability to detect and classify waste objects across five target categories using the prepared TACO test dataset.

The evaluation includes:

- Overall object-detection performance metrics.
- Per-class Precision, Recall, F1-score, and mAP.
- Confusion matrix analysis.
- Precision-Recall and other performance curves.
- Quantitative error analysis across the complete test split.
- Background noise and detection error analysis.
- Model strengths, weaknesses, and recommendations for future improvement.

The model achieved an overall **Precision of 53.69%**, **Recall of 42.57%**, and **mAP@50 of 42.14%**.

Metal and Plastic demonstrated comparatively stronger performance, while Glass and Organic/Trash were the most challenging categories.

The findings establish a measurable baseline for evaluating future versions of the CleanOps waste-detection model.

## 2. Introduction

Waste detection and classification are important components of the CleanOps smart cleaning management system.

The purpose of this evaluation is to assess the performance and reliability of the existing YOLOv8n model when detecting waste objects in images.

The main objectives are to:

1. Measure the overall detection performance of the trained model.
2. Evaluate performance separately for each of the five waste categories.
3. Analyze the confusion matrix and Precision-Recall curves.
4. Identify common false-positive, false-negative, and classification errors.
5. Investigate potential effects of background noise and visually ambiguous objects.
6. Identify the main strengths and weaknesses of the current model.
7. Provide evidence-based recommendations for future model improvements.

This task focuses on evaluating an existing trained model. No additional model training or optimization was performed as part of this evaluation.

## 3. Dataset and Evaluation Setup

### 3.1 Dataset Overview

The evaluation was performed using the prepared TACO test split adapted to the CleanOps five-class classification scheme.

The test dataset contains the following:

| Item | Value |
|---|---:|
| Test images | 607 |
| Test label files | 607 |
| Total ground-truth instances | 1,821 |
| Number of target classes | 5 |
| Missing label files | 0 |
| Malformed label rows | 0 |
| Exact duplicate bounding boxes remaining | 0 |

### 3.2 Target Classes

The model was evaluated on five waste categories:

1. Plastic
2. Paper/Cardboard
3. Glass
4. Metal
5. Organic/Trash

The model's class names and dataset configuration were checked to ensure that the model and test dataset used consistent class mappings.

### 3.3 Evaluation Configuration

The trained YOLOv8n checkpoint was evaluated against the prepared test dataset using the Ultralytics evaluation framework.

The evaluation covered all 607 test images.

The official evaluation metrics and the additional matching-based error analysis are presented separately in this report because they use different evaluation procedures.

## 4. Overall Model Evaluation

### 4.1 Overall Performance Metrics

The model was evaluated using the standard object-detection metrics provided by Ultralytics.

| Metric | Result |
|---|---:|
| Precision | 0.5369 (53.69%) |
| Recall | 0.4257 (42.57%) |
| mAP@50 | 0.4214 (42.14%) |
| mAP@50-95 | 0.3175 (31.75%) |
| F1-score | 0.4749 (47.49%) |

The F1-score was calculated from the reported overall Precision and Recall:

**F1 = 2 × (Precision × Recall) / (Precision + Recall)**

### 4.2 Metric Interpretation

- **Precision (53.69%):** Measures the proportion of predicted detections that are correct.
- **Recall (42.57%):** Measures the proportion of actual ground-truth objects successfully detected.
- **mAP@50 (42.14%):** Measures mean Average Precision at an Intersection over Union (IoU) threshold of 0.50.
- **mAP@50-95 (31.75%):** Measures mean Average Precision across IoU thresholds ranging from 0.50 to 0.95.
- **F1-score (47.49%):** Represents the harmonic mean of Precision and Recall.

### 4.3 Overall Performance Interpretation

The results indicate that the model can detect and classify waste objects, but its overall performance still has room for improvement.

The Recall score is lower than the Precision score, indicating that the model misses a considerable number of actual waste objects.

The difference between mAP@50 and mAP@50-95 also indicates that detection localization becomes more challenging under stricter IoU requirements.

These findings highlight the importance of improving both object detection and bounding-box localization.

## 5. Per-Class Performance Analysis

### 5.1 Per-Class Evaluation Metrics

The following table presents the evaluation results for each of the five target classes.

| Class | Images | Instances | Precision | Recall | F1-score | mAP@50 | mAP@50-95 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Plastic | 461 | 943 | 0.6689 | 0.6320 | 0.6499 | 0.6513 | 0.4687 |
| Paper/Cardboard | 119 | 153 | 0.6409 | 0.5132 | 0.5700 | 0.5427 | 0.4357 |
| Glass | 12 | 44 | 0.2125 | 0.2273 | 0.2196 | 0.1067 | 0.0485 |
| Metal | 93 | 156 | 0.7078 | 0.5962 | 0.6472 | 0.6339 | 0.5319 |
| Organic/Trash | 212 | 525 | 0.4544 | 0.1600 | 0.2367 | 0.1724 | 0.1027 |

### 5.2 Test Dataset Class Distribution

| Class | Instances | Percentage |
|---|---:|---:|
| Plastic | 943 | 51.78% |
| Paper/Cardboard | 153 | 8.40% |
| Glass | 44 | 2.42% |
| Metal | 156 | 8.57% |
| Organic/Trash | 525 | 28.83% |
| **Total** | **1,821** | **100%** |

### 5.3 Per-Class Performance Observations

**Plastic**

Plastic demonstrates comparatively strong detection performance, achieving an mAP@50 of 65.13% and Recall of 63.20%. It also represents the largest class in the test dataset.

**Metal**

Metal achieves the highest Precision among the five classes at 70.78%, with an mAP@50 of 63.39%. This indicates comparatively reliable predictions for this category.

**Paper/Cardboard**

Paper/Cardboard achieves moderate performance, with an mAP@50 of 54.27%. Further improvements in distinguishing it from visually similar categories may improve classification reliability.

**Glass**

Glass demonstrates the weakest overall performance, with an mAP@50 of 10.67% and mAP@50-95 of 4.85%. Its relatively limited representation in the test dataset may contribute to the difficulty of learning robust detection features for this class.

**Organic/Trash**

Organic/Trash has 525 ground-truth instances but achieves a Recall of only 16.00%. This indicates that a substantial number of objects in this category are missed by the model, making it one of the highest-priority categories for future improvement.

## 6. Confusion Matrix Analysis

The official confusion matrix was generated during model evaluation and saved at:

`docs/analytics/figures/yolo_confusion_matrix.png`

The confusion matrix includes the five target waste classes and an additional background category.

### 6.1 Confusion Matrix Structure

The Ultralytics confusion matrix convention used in this evaluation is:

- Rows represent predicted classes.
- Columns represent actual ground-truth classes.
- The background column represents unmatched predictions, corresponding to false positives.
- The background row represents ground-truth objects that were not detected, corresponding to false negatives.

### 6.2 Confusion Matrix Counts

The following table contains the counts from the official Ultralytics test evaluation. Rows are predicted classes; columns are ground-truth classes. The Background column contains unmatched predictions, and the Background row contains missed ground-truth objects. These counts use Ultralytics' confusion-matrix matching procedure and should not be combined with the separate fixed-threshold, class-agnostic matching analysis in Section 8.

| Predicted \ Ground truth | Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash | Background (unmatched predictions) |
|---|---:|---:|---:|---:|---:|---:|
| Plastic | 722 | 53 | 3 | 23 | 69 | 20,150 |
| Paper/Cardboard | 30 | 76 | 2 | 2 | 10 | 3,442 |
| Glass | 1 | 0 | 11 | 0 | 0 | 2,571 |
| Metal | 22 | 2 | 0 | 98 | 3 | 2,912 |
| Organic/Trash | 62 | 5 | 3 | 6 | 201 | 24,688 |
| Background (missed ground truth) | 106 | 17 | 25 | 27 | 242 | 0 |

Correct-class matches are the diagonal values. For example, the matrix records 722 correctly matched Plastic objects, 98 Metal objects, and 11 Glass objects. The Background row totals 417 missed objects; the Background column totals 53,763 unmatched predictions under the confusion-matrix procedure. They are not equivalent to the separate 832 false negatives and 489 false positives from the stricter one-to-one matching analysis in Section 8, which uses an explicitly stated confidence threshold of 0.25 and class-agnostic IoU matching.

### 6.3 Interpretation

The confusion matrix provides information about:

- Correctly classified detections.
- Incorrect class assignments.
- False-positive predictions.
- Missed ground-truth objects.

The evaluation indicates that Plastic appears frequently as an incorrect predicted category for other waste types.

This suggests that the model sometimes assigns the Plastic class to objects belonging to visually different waste categories.

The confusion matrix also highlights the importance of improving the distinction between visually similar or ambiguous waste objects. The large unmatched-prediction counts should be interpreted in light of the Ultralytics confusion-matrix matching threshold and the separate thresholded error analysis; they do not by themselves prove that background noise caused the predictions.

## 7. Precision-Recall and Performance Curves

The evaluation generated the following performance plots:

- `BoxPR_curve.png`
- `BoxF1_curve.png`
- `BoxP_curve.png`
- `BoxR_curve.png`

These plots provide additional information about model behavior under different confidence thresholds.

### 7.1 Precision-Recall Curve

The Precision-Recall curve illustrates the relationship between Precision and Recall at different confidence thresholds.

It helps evaluate the trade-off between reducing incorrect detections and successfully detecting more actual objects.

### 7.2 F1 Curve

The F1 curve illustrates how the F1-score changes as the confidence threshold varies.

It can help identify a suitable operating threshold that balances Precision and Recall.

### 7.3 Precision Curve

The Precision curve shows how prediction Precision changes as the confidence threshold increases.

Higher confidence thresholds may reduce false-positive predictions, although they can also remove valid detections.

### 7.4 Recall Curve

The Recall curve illustrates how the proportion of detected ground-truth objects changes with the confidence threshold.

These curves can support future confidence-threshold selection and model optimization.

## 8. Quantitative Error Analysis

An additional matching-based error analysis was performed across all 607 test images to investigate the model's detection behavior in greater detail.

### 8.1 Error Analysis Configuration

| Parameter | Value |
|---|---:|
| Test images processed | 607 |
| Prediction confidence threshold | 0.25 |
| Prediction NMS IoU threshold | 0.70 |
| Ground-truth matching IoU threshold | 0.50 |

The analysis used greedy one-to-one IoU-based bounding-box matching.

Matching was performed independently of the predicted class so that a detected object assigned to an incorrect class could be counted as a misclassification rather than simultaneously being counted as an unmatched prediction and a missed object.

### 8.2 Error Summary

| Result Type | Count |
|---|---:|
| Correct detections | 833 |
| Misclassifications | 156 |
| False Positives | 489 |
| False Negatives | 832 |

**Important:** These counts belong to the additional matching-based analysis at the specified thresholds. They are not replacements for the official Ultralytics evaluation metrics reported in Section 4.

### 8.3 False Positives and False Negatives by Class

| Class | False Positives | False Negatives |
|---|---:|---:|
| Plastic | 264 | 313 |
| Paper/Cardboard | 38 | 44 |
| Glass | 40 | 32 |
| Metal | 29 | 42 |
| Organic/Trash | 118 | 401 |
| **Total** | **489** | **832** |

### 8.4 Most Frequent Classification Confusions

The most frequent incorrect class assignments identified by the matching-based analysis were:

| Actual Class | Predicted Class | Count |
|---|---|---:|
| Organic/Trash | Plastic | 37 |
| Paper/Cardboard | Plastic | 34 |
| Metal | Plastic | 20 |
| Plastic | Paper/Cardboard | 20 |
| Plastic | Metal | 19 |
| Plastic | Organic/Trash | 17 |

### 8.5 Main Error Analysis Findings

1. **Organic/Trash has the highest number of false negatives (401).** This indicates that the model frequently misses objects belonging to this category.

2. **Plastic has the highest number of false positives (264).** The model sometimes predicts Plastic in locations where no matching ground-truth object exists.

3. **Plastic is a frequent incorrect predicted class.** It appears as the predicted class for several other categories, including Organic/Trash, Paper/Cardboard, and Metal.

4. **Glass remains a challenging category.** Its weak official evaluation results are consistent with its limited representation in the test dataset.

These findings identify the main detection and classification weaknesses that should be addressed in future development.

## 9. Background Noise and Detection Error Analysis

Background noise and visually ambiguous objects can affect object-detection performance.

In the additional matching-based analysis, 489 predictions were classified as false positives because they did not match a ground-truth object under the selected matching criteria.

Potential explanations include:

- Background patterns that resemble waste objects.
- Visually ambiguous objects.
- Incorrect object localization.
- Incorrect classification.
- Possible annotation omissions.

However, the false-positive count alone does not establish that all unmatched predictions were caused by background noise.

A separate visual inspection is necessary to confirm the specific cause of individual detection errors.

The analysis also identified 832 false negatives, showing that the model misses a considerable number of actual waste objects, particularly Organic/Trash and Plastic.

### 9.1 Limited Visual Error Review

A limited manual review was performed on three images selected from the representative error-review sample.

The review compared model predictions with the corresponding ground-truth annotations and examined examples of correct detections, class confusion, overlapping predictions, and unmatched detections.

Seven associated review records were marked as verified in the manual review table.

This review was exploratory and limited in scope. It does not represent a complete visual inspection of all 30 sampled error records or all errors across the test dataset.

The manually reviewed examples were not used to modify the official evaluation metrics or the aggregate matching-based error counts.

Consequently, the quantitative results remain based on the complete 607-image test split, while the visual review provides limited qualitative observations.

## 10. Model Strengths and Weaknesses

### 10.1 Strengths

- The model successfully detects objects from all five target waste categories.
- Metal achieves the highest Precision among the five classes.
- Plastic and Metal demonstrate comparatively stronger mAP@50 results.
- The evaluation covers the complete test split of 607 images.
- Dataset labels and class mappings were checked before evaluation.
- The additional matching-based analysis provides detailed information about common detection errors.

### 10.2 Weaknesses

- Overall Recall is relatively low at 42.57%.
- Organic/Trash has a particularly low Recall of 16.00%.
- Glass has the weakest mAP@50 and mAP@50-95 results.
- The matching-based analysis identifies a considerable number of false positives and false negatives.
- Several waste categories are frequently confused with Plastic.
- Some predictions do not sufficiently overlap with their corresponding ground-truth bounding boxes.

## 11. Recommendations for Future Improvement

Based on the evaluation results, the following improvements are recommended for future model development.

1. **Improve Underrepresented Classes:** Increase and diversify training examples for Glass and other challenging waste categories.

2. **Improve Organic/Trash Detection:** Investigate the high false-negative count and low Recall to improve the model's ability to detect this category.

3. **Reduce False Positives:** Review unmatched predictions and identify recurring background patterns or visually confusing objects.

4. **Improve Class Discrimination:** Introduce more representative examples of visually similar waste categories to reduce incorrect classification.

5. **Review Bounding-Box Localization:** Examine missed objects and incorrectly localized predictions to improve detection accuracy.

6. **Experiment with Confidence Thresholds:** Evaluate different confidence thresholds to find a more suitable balance between Precision and Recall.

7. **Explore Data Augmentation:** Experiment with suitable augmentation techniques to improve robustness under different lighting, background, scale, and object appearance conditions.

8. **Maintain Consistent Evaluation:** Evaluate future model versions using the same test split and evaluation procedure to enable fair performance comparisons.

These recommendations describe possible future improvements. They are not experiments claimed to have been completed during the current evaluation.

## 12. Technical Defense Preparation

The following points summarize the main technical aspects that should be explained during a project evaluation or technical defense.

### 12.1 Why Was YOLOv8n Evaluated?

YOLOv8n is the existing trained object-detection model used in the CleanOps waste-detection pipeline. The purpose of this task was to measure its current performance and identify areas requiring improvement.

### 12.2 What Dataset Was Used?

The prepared TACO five-class test split was used. It contains 607 images and 1,821 ground-truth object instances across five waste categories.

### 12.3 Which Metrics Were Used?

The evaluation used Precision, Recall, F1-score, mAP@50, and mAP@50-95.

These metrics measure prediction correctness, object coverage, the balance between Precision and Recall, and localization quality at different IoU thresholds.

### 12.4 Which Class Performed Best?

Metal achieved the highest Precision at 70.78%, while Plastic achieved the highest mAP@50 at 65.13%.

### 12.5 Which Classes Need the Most Improvement?

Glass achieved the lowest mAP@50 at 10.67%, while Organic/Trash achieved the lowest Recall at 16.00%.

### 12.6 What Is the Difference Between False Positive and False Negative?

- **False Positive:** The model predicts an object where no matching ground-truth object exists.
- **False Negative:** A real ground-truth object is not detected by the model.

### 12.7 What Is a Misclassification?

A misclassification occurs when the model detects an object at the correct location but assigns it to an incorrect waste category.

### 12.8 Why Was an Additional Error Analysis Performed?

The official evaluation metrics summarize overall model performance. The additional matching-based analysis provides more detailed information about correct detections, false positives, false negatives, and class confusion.

### 12.9 What Did the Error Analysis Reveal?

The analysis identified 489 false positives, 832 false negatives, and 156 misclassifications. Organic/Trash had the highest number of false negatives, while Plastic had the highest number of false positives.

### 12.10 Was Background Noise Confirmed as the Cause of All False Positives?

No. Unmatched predictions may be associated with background noise, localization problems, classification errors, or annotation omissions. Individual visual inspection is necessary to establish the cause of a specific error.

### 12.11 Was the Model Retrained During This Task?

No. The task focused on evaluating the existing trained checkpoint. Recommendations for future training and optimization were documented separately.

### 12.12 What Is the Main Outcome of This Evaluation?

The evaluation establishes a quantitative performance baseline, identifies the weakest waste categories, highlights common detection errors, and provides recommendations for future improvements to the CleanOps waste-detection pipeline.

## 13. Conclusion

This evaluation provides a quantitative and qualitative assessment of the YOLOv8n waste-detection model developed for the CleanOps project.

The model achieved an overall Precision of 53.69%, Recall of 42.57%, mAP@50 of 42.14%, and mAP@50-95 of 31.75%.

Metal and Plastic demonstrated comparatively stronger detection performance, while Glass and Organic/Trash require further improvement.

The additional matching-based analysis across all 607 test images identified false positives, false negatives, and frequent class confusions. A limited manual review of three images provided additional qualitative observations without changing the aggregate evaluation results.

The findings establish a measurable baseline for the current model and identify the main areas that should be addressed in future development.

Overall, this evaluation supports the assessment of the CleanOps AI pipeline and provides a foundation for comparing future model improvements.

## 14. Deliverables

The three required task deliverables are:

1. **Evaluation Notebook:** `data/notebooks/yolov8_model_evaluation.ipynb`
2. **Confusion Matrix:** `docs/analytics/figures/yolo_confusion_matrix.png`
3. **Evaluation Report:** `docs/analytics/model_evaluation_report.md`

The evaluation notebook contains the evaluation workflow and analysis, the confusion matrix provides a visual summary of classification and detection errors, and this report documents the methodology, quantitative results, findings, limitations, and recommendations.

---

**End of Report**