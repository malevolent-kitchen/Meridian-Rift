// import { ByondUi } from 'tgui-core/components'; // @mod REMOVAL - native UI menu avoidance
import { ByondUi } from '../../layouts/ByondUi'; // @mod ADDITION - native UI menu avoidance

export const CharacterPreview = (props: {
  className?: string; // @mod ADDITION - caller-owned preview geometry
  width?: string; // @mod ADDITION
  height: string;
  id: string;
}) => {
  const { width = '272px' } = props; // @mod ADDITION
  return (
    <ByondUi
      className={props.className} // @mod ADDITION - caller-owned preview geometry
      width={width} // @mod WAS: width="220px"
      height={props.height}
      params={{
        id: props.id,
        type: 'map',
      }}
    />
  );
};
