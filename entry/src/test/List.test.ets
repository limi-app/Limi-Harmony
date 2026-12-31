import localUnitTest from './LocalUnit.test';
import linkExtractorTest from './LinkExtractor.test';
import contentHashTest from './ContentHash.test';
import schemeStyleTest from './SchemeStyle.test';
import limiIrModelTest from './LimiIrModel.test';

export default function testsuite() {
  localUnitTest();
  linkExtractorTest();
  contentHashTest();
  schemeStyleTest();
  limiIrModelTest();
}
