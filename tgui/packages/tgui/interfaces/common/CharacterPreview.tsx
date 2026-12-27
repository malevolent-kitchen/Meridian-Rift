// import { ByondUi } from 'tgui-core/components'; // @mod REMOVE - native UI menu avoidance
import { ByondUi } from '../../layouts/ByondUi'; // @mod ADD - native UI menu avoidance

export const CharacterPreview = (props: {
  className?: string; // @mod ADD - caller-owned preview geometry
  width?: string; // @mod ADD
  height: string;
  id: string;
}) => {
  const { width = '272px' } = props; // @mod ADD
  return (
    <ByondUi
      className={props.className} // @mod ADD - caller-owned preview geometry
      width={width} // @mod WAS: width="220px"
      height={props.height}
      params={{
        id: props.id,
        type: 'map',
      }}
    />
  );
};
