#ifndef HOMOGRAPHY_API_H
#define HOMOGRAPHY_API_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C"
{
#endif

#if _WIN32
#define FFI_PLUGIN_EXPORT __declspec(dllexport)
#else
#define FFI_PLUGIN_EXPORT __attribute__((visibility("default")))
#endif

    /**
     * Result of homography detection
     */
    typedef struct
    {
        // Position of anchor center on scene (pixels)
        float center_x;
        float center_y;

        // Rotation angle (radians, clockwise)
        float rotation;

        // Scale factor (1.0 = same size as anchor)
        float scale;

        // 3x3 homography matrix (row-major order)
        // Transforms points from anchor to scene coordinates
        double homography[9];

        // Four corners of the detected anchor on scene (clockwise from top-left)
        float corners[8]; // [x0,y0, x1,y1, x2,y2, x3,y3]

        // Number of good matches found
        int num_matches;

        // Status code:
        //   1 = success (anchor found)
        //   0 = anchor not found (not enough matches or bad homography)
        //  -1 = error (invalid input)
        //  -2 = error (failed to decode anchor image)
        //  -3 = error (failed to decode scene image)
        int status;
    } HomographyResult;

    /**
     * Find anchor image on scene image and compute homography
     *
     * @param anchor_bytes  Encoded image bytes of anchor (JPEG/PNG)
     * @param anchor_size   Size of anchor_bytes in bytes
     * @param scene_bytes   Encoded image bytes of scene (JPEG/PNG)
     * @param scene_size    Size of scene_bytes in bytes
     * @return HomographyResult with detection results
     *
     * Note: Both images should be encoded as JPEG or PNG.
     * The function will decode them internally.
     */
    FFI_PLUGIN_EXPORT HomographyResult hg_find_homography(
        const uint8_t *anchor_bytes, size_t anchor_size,
        const uint8_t *scene_bytes, size_t scene_size);

    /**
     * Find anchor image on scene image (raw pixel data version)
     *
     * @param anchor_data     Raw pixel data of anchor (RGB or RGBA)
     * @param anchor_width    Width of anchor image
     * @param anchor_height   Height of anchor image
     * @param anchor_channels Number of channels (3 for RGB, 4 for RGBA)
     * @param scene_data      Raw pixel data of scene
     * @param scene_width     Width of scene image
     * @param scene_height    Height of scene image
     * @param scene_channels  Number of channels (3 for RGB, 4 for RGBA)
     * @return HomographyResult with detection results
     */
    FFI_PLUGIN_EXPORT HomographyResult hg_find_homography_raw(
        const uint8_t *anchor_data, int anchor_width, int anchor_height, int anchor_channels,
        const uint8_t *scene_data, int scene_width, int scene_height, int scene_channels);

    /**
     * Compute homography from matched point pairs (from external matcher like LightGlue)
     *
     * @param pts0_x       Array of X coordinates for anchor points
     * @param pts0_y       Array of Y coordinates for anchor points
     * @param pts1_x       Array of X coordinates for scene points
     * @param pts1_y       Array of Y coordinates for scene points
     * @param num_points   Number of point pairs
     * @param anchor_width  Width of anchor image (for corner calculation)
     * @param anchor_height Height of anchor image (for corner calculation)
     * @return HomographyResult with detection results
     *
     * Note: Requires at least 4 point pairs. Uses RANSAC for robust estimation.
     */
    FFI_PLUGIN_EXPORT HomographyResult hg_find_homography_from_points(
        const float *pts0_x, const float *pts0_y,
        const float *pts1_x, const float *pts1_y,
        int num_points,
        int anchor_width, int anchor_height);

    /**
     * Get library version string
     * @return Version string (e.g., "1.0.0")
     */
    FFI_PLUGIN_EXPORT const char *hg_lib_version(void);

#ifdef __cplusplus
}
#endif

#endif // HOMOGRAPHY_API_H
