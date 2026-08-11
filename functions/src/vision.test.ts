import { visionProcessor } from './vision';

// Mock the Google Cloud Vision library
jest.mock('@google-cloud/vision');
jest.mock('firebase-admin');

describe('visionProcessor', () => {
  // Mock implementations
  const mockLabelDetection = jest.fn();
  const mockTextDetection = jest.fn();

  beforeEach(() => {
    jest.clearAllMocks();
    // @ts-ignore
    require.mock('@google-cloud/vision').ImageAnnotatorClient.mockImplementation(() => ({
      labelDetection: mockLabelDetection,
      textDetection: mockTextDetection,
    }));
  });

  const createValidEvent = (url: string) => ({
    url,
  });

  it('should throw an error if not authenticated', async () => {
    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: null };

    await expect(visionProcessor(data, context)).rejects.toThrow(
      'Function must be called while authenticated.'
    );
  });

  it('should throw an error if image URL is missing', async () => {
    const data = { url: '' };
    const context = { auth: { uid: 'test-user' } };

    await expect(visionProcessor(data, context)).rejects.toThrow(
      'Image URL must be provided.'
    );
  });

  it('should process labels and text to extract items', async () => {
    mockLabelDetection.mockResolvedValue([{
      labelAnnotations: [
        { description: 'Elma', score: 0.9 },
        { description: 'Armut', score: 0.75 }
      ]
    }]);
    mockTextDetection.mockResolvedValue([{
      textAnnotations: [
        { description: 'Elma 2 kg\nArmut 1 adet' }
      ]
    }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(Array.isArray(result)).toBe(true);
    expect(result.length).toBeGreaterThan(0);

    // Check for Elma
    const elmaItem = result.find(item => item.displayName === 'Elma');
    expect(elmaItem).toBeDefined();
    expect(elmaItem?.quantity).toBe(2);
    expect(elmaItem?.unit).toBe('kg');
    expect(elmaItem?.confidence).toBeCloseTo(0.9); // label confidence higher than text

    // Check for Armut
    const armutItem = result.find(item => item.displayName === 'Armut');
    expect(armutItem).toBeDefined();
    expect(armutItem?.quantity).toBe(1);
    expect(armitem?.unit).toBe('adet');
  });

  it('should extract brand from known brands in text', async () => {
    mockLabelDetection.mockResolvedValue([{ labelAnnotations: [] }]);
    mockTextDetection.mockResolvedValue([{
      textAnnotations: [
        { description: 'Pınar Sut 1 litre' }
      ]
    }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(result.length).toBe(1);
    expect(result[0].brand).toBe('Pinar');
    expect(result[0].displayName).toBe('Sut');
    expect(result[0].quantity).toBe(1);
    expect(result[0].unit).toBe('litre');
  });

  it('should infer category from labels or text', async () => {
    mockLabelDetection.mockResolvedValue([{
      labelAnnotations: [
        { description: 'Zeytinyağı', score: 0.95 }
      ]
    }]);
    mockTextDetection.mockResolvedValue([{ textAnnotations: [] }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(result.length).toBe(1);
    expect(result[0].displayName).toBe('Zeytinyağı');
    expect(result[0].category).toBe('zeytinyagli');
  });

  it('should deduplicate items keeping highest confidence', async () => {
    mockLabelDetection.mockResolvedValue([{
      labelAnnotations: [
        { description: 'Elma', score: 0.8 },
        { description: 'Elma', score: 0.9 }, // Higher confidence
        { description: 'Armut', score: 0.85 }
      ]
    }]);
    mockTextDetection.mockResolvedValue([{ textAnnotations: [] }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(result.length).toBe(2); // Elma and Armut
    const elmaItem = result.find(item => item.displayName === 'Elma');
    expect(elmaItem?.confidence).toBeCloseTo(0.9);
    const armutItem = result.find(item => item.displayName === 'Armut');
    expect(armitem?.confidence).toBeCloseTo(0.85);
  });

  it('should handle Turkish units correctly', async () => {
    mockLabelDetection.mockResolvedValue([{ labelAnnotations: [] }]);
    mockTextDetection.mockResolvedValue([{
      textAnnotations: [
        { description: 'Un 1 kilo\nŞeker 500 gram\nYumurta 2 adet' }
      ]
    }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(result.length).toBe(3);

    const unItem = result.find(item => item.displayName === 'Un');
    expect(unItem?.quantity).toBe(1);
    expect(unItem?.unit).toBe('kg'); // kilo normalized to kg

    const sekerItem = result.find(item => item.displayName === 'Şeker');
    expect(sekerItem?.quantity).toBe(500);
    expect(sekerItem?.unit).toBe('gram');

    const yumurtaItem = result.find(item => item.displayName === 'Yumurta');
    expect(yumurtaItem?.quantity).toBe(2);
    expect(yumurtaItem?.unit).toBe('adet');
  });

  it('should handle errors from storage download', async () => {
    // @ts-ignore
    const mockBucket = { file: jest.fn().mockReturnValue({ download: jest.fn().mockRejectedValue(new Error('Storage error')) }) };
    // @ts-ignore
    require.mock('firebase-admin').storage = () => ({ bucket: () => mockBucket });

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    await expect(visionProcessor(data, context)).rejects.toThrow(
      'Unable to process image: Storage error'
    );
  });

  it('should handle errors from Vision API', async () => {
    mockLabelDetection.mockRejectedValue(new Error('Vision API error'));

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    await expect(visionProcessor(data, context)).rejects.toThrow(
      'Unable to process image: Vision API error'
    );
  });

  it('should return empty array when no items detected', async () => {
    mockLabelDetection.mockResolvedValue([{ labelAnnotations: [] }]);
    mockTextDetection.mockResolvedValue([{ textAnnotations: [] }]);

    const data = createValidEvent('https://firebasestorage.googleapis.com/v0/b/test-bucket/o/images%2Ftest.jpg');
    const context = { auth: { uid: 'test-user' } };

    const result = await visionProcessor(data, context);

    expect(Array.isArray(result)).toBe(true);
    expect(result.length).toBe(0);
  });
});